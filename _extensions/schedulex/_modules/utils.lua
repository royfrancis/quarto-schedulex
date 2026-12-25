--- @module utils
--- @license MIT
--- Shared helpers for parsing, coercion, encoding, and label handling.

local M = {}

--- Convert kebab-case to camelCase.
--- @param str string
--- @return string
function M.camel_case(str)
  if type(str) ~= "string" or not str:find("-") then
    return str
  end

  local result = ""
  local next_upper = false
  for i = 1, #str do
    local c = str:sub(i, i)
    if c == "-" then
      next_upper = true
    elseif next_upper then
      result = result .. c:upper()
      next_upper = false
    else
      result = result .. c
    end
  end
  return result
end

--- Escape a string for JSON output.
--- @param str string
--- @return string
function M.json_escape(str)
  return (str
    :gsub('\\', '\\\\')
    :gsub('"', '\\"')
    :gsub('\n', '\\n')
    :gsub('\r', '\\r')
    :gsub('\t', '\\t')
    :gsub('%c', function(c) return string.format('\\u%04x', c:byte()) end)
    -- The JSON is written into a script element, which "</script>" would end
    :gsub('<', '\\u003c'))
end

--- Check whether a table is a dense numeric array.
--- @param tbl any
--- @return boolean
function M.is_array(tbl)
  if type(tbl) ~= "table" then
    return false
  end

  local count = 0
  for key, _ in pairs(tbl) do
    if type(key) ~= "number" then
      return false
    end
    count = count + 1
  end

  for i = 1, count do
    if tbl[i] == nil then
      return false
    end
  end

  return true
end

--- Convert any pandoc/meta scalar to plain string when needed.
--- @param value any
--- @return string
function M.to_plain_string(value)
  if type(value) == "string" then
    return value
  end
  return pandoc.utils.stringify(value)
end

--- Normalize a scalar value to JSON-safe primitive or string.
--- @param value any
--- @return any
function M.normalize_scalar(value)
  local value_type = type(value)
  if value_type == "string" or value_type == "number" or value_type == "boolean" then
    return value
  end
  if value_type == "nil" then
    return nil
  end
  return M.to_plain_string(value)
end

--- Parse string-like booleans to Lua booleans.
--- @param value any
--- @return boolean|nil
function M.parse_boolean(value)
  if type(value) == "boolean" then
    return value
  end

  if type(value) == "string" then
    local lowered = value:lower()
    if lowered == "true" then
      return true
    end
    if lowered == "false" then
      return false
    end
  end

  return nil
end

--- Convert pandoc metadata objects recursively into plain Lua values.
--- @param value any
--- @return any
function M.meta_to_lua(value)
  if type(value) ~= "table" then
    return value
  end

  local pandoc_type = pandoc.utils.type(value)
  if pandoc_type == "Inlines" or pandoc_type == "Blocks" then
    return pandoc.utils.stringify(value)
  end

  if M.is_array(value) then
    local items = {}
    for _, item in ipairs(value) do
      table.insert(items, M.meta_to_lua(item))
    end
    return items
  end

  local mapped = {}
  for key, item in pairs(value) do
    mapped[key] = M.meta_to_lua(item)
  end
  return mapped
end

--- Encode a Lua value as JSON.
--- Object keys are emitted in sorted order for deterministic output.
--- @param value any
--- @return string
function M.json_encode(value)
  local value_type = type(value)
  if value_type == "nil" then
    return "null"
  end
  if value_type == "boolean" then
    return value and "true" or "false"
  end
  if value_type == "number" then
    return tostring(value)
  end
  if value_type == "string" then
    return '"' .. M.json_escape(value) .. '"'
  end
  if value_type ~= "table" then
    return '"' .. M.json_escape(M.to_plain_string(value)) .. '"'
  end

  if M.is_array(value) then
    local items = {}
    for _, item in ipairs(value) do
      table.insert(items, M.json_encode(item))
    end
    return "[" .. table.concat(items, ",") .. "]"
  end

  local keys = {}
  for key, _ in pairs(value) do
    table.insert(keys, key)
  end
  table.sort(keys, function(a, b)
    return tostring(a) < tostring(b)
  end)

  local items = {}
  for _, key in ipairs(keys) do
    table.insert(items, '"' .. M.json_escape(tostring(key)) .. '":' .. M.json_encode(value[key]))
  end
  return "{" .. table.concat(items, ",") .. "}"
end

--- Escape text for safe HTML attribute usage.
--- @param s string
--- @return string
function M.escape_html_attr(s)
  local out = s
  out = out:gsub("&", "&amp;")
  out = out:gsub('"', "&quot;")
  out = out:gsub("'", "&#39;")
  out = out:gsub("<", "&lt;")
  out = out:gsub(">", "&gt;")
  return out
end

--- Build deterministic short hash from input using djb2.
--- @param s string
--- @return string
function M.hash_string(s)
  local hash = 5381
  for i = 1, #s do
    hash = (hash * 33 + string.byte(s, i)) % 0x100000000
  end
  return string.format("%08x", hash)
end

--- Check if shortcode label contains only safe characters.
--- @param label string
--- @return boolean
function M.is_valid_label(label)
  return type(label) == "string" and label:find("^[%w%-_]+$") ~= nil
end

--- Strip one pair of surrounding matching quotes.
--- @param s string|nil
--- @return string|nil
function M.strip_surrounding_quotes(s)
  if s == nil or #s < 2 then
    return s
  end

  local first = s:sub(1, 1)
  local last = s:sub(-1)
  if (first == '"' and last == '"') or (first == "'" and last == "'") then
    return s:sub(2, -2)
  end

  return s
end

--- Read a shortcode kwarg as an unquoted string.
--- @param kwargs table
--- @param key string
--- @return string
function M.get_kwarg(kwargs, key)
  if kwargs[key] == nil then
    return ""
  end
  return M.strip_surrounding_quotes(pandoc.utils.stringify(kwargs[key])) or ""
end

--- Build deterministic signature for kwargs by key-sorted concatenation.
--- @param kwargs table
--- @return string
function M.kwargs_signature(kwargs)
  local keys = {}
  for key, _ in pairs(kwargs or {}) do
    table.insert(keys, tostring(key))
  end
  table.sort(keys)

  local parts = {}
  for _, key in ipairs(keys) do
    local value = kwargs[key]
    local normalized = M.meta_to_lua(value)
    table.insert(parts, key .. "=" .. M.json_encode(normalized))
  end

  return table.concat(parts, "|")
end

return M
