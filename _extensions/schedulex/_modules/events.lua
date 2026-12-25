--- @module events
--- @license MIT
--- Event parsing and normalization helpers.

local function load_module(path)
  return require(quarto.utils.resolve_path(path):gsub("%.lua$", ""))
end

local utils = load_module("_modules/utils.lua")

local M = {}

local REQUIRED_COLUMNS = {
  id = true,
  start = true,
  ["end"] = true,
}

local SUPPORTED_EVENT_KEYS = {
  id = true,
  title = true,
  start = true,
  ["end"] = true,
  description = true,
  location = true,
  people = true,
  calendarId = true,
}

--- Split a row by separator with RFC 4180 quoted-field support.
--- Quoted fields may contain the separator or double-quotes (escaped as "").
--- @param line string
--- @param sep string
--- @return table, table  parts, quoted-flags (parallel boolean array)
local function split_row(line, sep)
  local parts = {}
  local quoted = {}
  local i = 1
  local len = #line
  local sep_len = #sep

  while true do
    if i > len then
      -- trailing separator: append empty field
      table.insert(parts, "")
      table.insert(quoted, false)
      break
    end

    if line:sub(i, i) == '"' then
      local field = {}
      i = i + 1
      while i <= len do
        local ch = line:sub(i, i)
        if ch == '"' then
          if line:sub(i + 1, i + 1) == '"' then
            table.insert(field, '"')
            i = i + 2
          else
            i = i + 1
            break
          end
        else
          table.insert(field, ch)
          i = i + 1
        end
      end
      table.insert(parts, table.concat(field))
      table.insert(quoted, true)
      if line:sub(i, i + sep_len - 1) == sep then
        i = i + sep_len
      else
        break
      end
    else
      local sep_start = line:find(sep, i, true)
      if not sep_start then
        table.insert(parts, line:sub(i))
        table.insert(quoted, false)
        break
      end
      table.insert(parts, line:sub(i, sep_start - 1))
      table.insert(quoted, false)
      i = sep_start + sep_len
    end
  end

  return parts, quoted
end

--- Trim leading/trailing whitespace.
--- @param value string
--- @return string
local function trim(value)
  return (value or ""):match("^%s*(.-)%s*$")
end

--- Normalize header names for validation.
--- @param value string
--- @return string
local function normalize_header(value)
  local normalized = trim(value):lower()
  normalized = normalized:gsub("^\239\187\191", "")
  normalized = normalized:gsub("_", "-")
  normalized = normalized:gsub("%s+", "")
  return normalized
end

--- Decode escaped separators like \t or \n.
--- @param value string
--- @return string
function M.decode_separator(value)
  -- Quarto trims a tab in YAML metadata, which leaves an empty value
  if value == "" then
    return "\t"
  end
  if value == "\\t" then
    return "\t"
  end
  if value == "\\n" then
    return "\n"
  end
  if value == "\\r" then
    return "\r"
  end
  return value
end

--- Read events from a delimited text file.
--- @param path string
--- @param sep string|nil
--- @return table, string|nil
function M.read_file_events(path, sep)
  local file = io.open(path, "r")
  if not file then
    return {}, string.format("Could not read events file '%s'.", path)
  end

  local lines = {}
  for line in file:lines() do
    -- strip Windows-style carriage return so \r\n files parse correctly
    line = line:gsub("\r$", "")
    if line ~= "" then
      table.insert(lines, line)
    end
  end
  file:close()

  if #lines == 0 then
    return {}, string.format("Could not parse events file '%s': file is empty.", path)
  end

  local separator = sep or "\t"
  local headers = split_row(lines[1], separator)
  local normalized_headers = {}
  local seen_headers = {}

  for index, header in ipairs(headers) do
    local normalized = normalize_header(header)
    if normalized == "" then
      return {}, string.format("Could not parse events file '%s': header column %d is blank.", path, index)
    end
    if seen_headers[normalized] then
      return {}, string.format("Could not parse events file '%s': duplicate header '%s'.", path, trim(header))
    end
    seen_headers[normalized] = true
    normalized_headers[index] = normalized
  end

  local missing = {}
  for required, _ in pairs(REQUIRED_COLUMNS) do
    if not seen_headers[required] then
      table.insert(missing, required)
    end
  end

  if #missing > 0 then
    table.sort(missing)
    return {}, string.format(
      "Could not parse events file '%s': missing required column(s): %s. Check file-sep and header names.",
      path,
      table.concat(missing, ", ")
    )
  end

  -- Find the people column index (may not exist).
  local people_col = nil
  for idx, h in ipairs(normalized_headers) do
    if h == "people" then
      people_col = idx
      break
    end
  end

  -- Parse all data rows, storing parts and quoting flags.
  local all_parts = {}
  local all_quoted = {}
  for i = 2, #lines do
    local parts, row_quoted = split_row(lines[i], separator)
    table.insert(all_parts, parts)
    table.insert(all_quoted, row_quoted)
  end

  -- Determine whether to comma-split the people field:
  -- only when ALL non-empty people values in the file were quoted.
  local split_people = false
  if people_col then
    local any_people = false
    local all_consistently_quoted = true
    for i, parts in ipairs(all_parts) do
      local val = parts[people_col]
      if val and val ~= "" then
        any_people = true
        if not all_quoted[i][people_col] then
          all_consistently_quoted = false
          break
        end
      end
    end
    split_people = any_people and all_consistently_quoted
  end

  -- Build the event list.
  local events = {}
  for i, parts in ipairs(all_parts) do
    local event = {}
    for index, header in ipairs(normalized_headers) do
      local raw_value = parts[index]
      if raw_value and raw_value ~= "" then
        if header == "people" then
          if split_people then
            local arr = {}
            for part in raw_value:gmatch("[^,]+") do
              local t = trim(part)
              if t ~= "" then table.insert(arr, t) end
            end
            if #arr > 0 then event[header] = arr end
          else
            event[header] = { trim(raw_value) }
          end
        else
          event[header] = trim(raw_value)
        end
      end
    end
    if next(event) then
      table.insert(events, event)
    end
  end

  return events, nil
end

--- Normalize one event object to camelCase keys.
--- @param event table
--- @return table
function M.normalize_event(event)
  local normalized = {}

  for key, value in pairs(event) do
    local normalized_key = key
    if type(key) == "string" and key:sub(1, 1) ~= "_" then
      normalized_key = utils.camel_case(key)
    end

    if not SUPPORTED_EVENT_KEYS[normalized_key] then
      goto continue
    end

    if normalized_key == "people" then
      if type(value) == "table" and utils.is_array(value) then
        local items = {}
        for _, item in ipairs(value) do
          table.insert(items, utils.normalize_scalar(item))
        end
        normalized[normalized_key] = items
      elseif type(value) == "string" and value ~= "" then
        -- fallback for YAML scalar: treat whole value as single person
        normalized[normalized_key] = { value }
      end
    elseif type(value) == "table" then
      if utils.is_array(value) then
        local items = {}
        for _, item in ipairs(value) do
          if type(item) == "table" then
            table.insert(items, M.normalize_event(item))
          else
            table.insert(items, utils.normalize_scalar(item))
          end
        end
        normalized[normalized_key] = items
      else
        normalized[normalized_key] = M.normalize_event(value)
      end
    else
      normalized[normalized_key] = utils.normalize_scalar(value)
    end

    ::continue::
  end

  return normalized
end

--- Normalize a list of event objects.
--- @param events table|nil
--- @return table
function M.normalize_events(events)
  local normalized = {}

  for _, event in ipairs(events or {}) do
    if type(event) == "table" then
      table.insert(normalized, M.normalize_event(event))
    end
  end

  return normalized
end

return M
