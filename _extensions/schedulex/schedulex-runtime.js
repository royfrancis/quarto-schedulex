(function () {
  const VIEWS = {
    'week': 'createViewWeek',
    'day': 'createViewDay',
    'month-grid': 'createViewMonthGrid',
    'month-agenda': 'createViewMonthAgenda',
  };

  function normalizeEventDateTime(value, isEnd) {
    const text = String(value === undefined || value === null ? '' : value).trim();
    if (/^\d{4}-\d{2}-\d{2}$/.test(text)) {
      return text + (isEnd ? ' 23:59' : ' 00:00');
    }

    const match = text.match(/^(\d{4}-\d{2}-\d{2})[ T](\d{2}:\d{2})/);
    return match ? match[1] + ' ' + match[2] : null;
  }

  // Without a time zone, the browser's own time zone is used
  function nowText(timeZone) {
    const map = {};
    new Intl.DateTimeFormat('en-CA', {
      timeZone: timeZone || undefined,
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit',
      hourCycle: 'h23',
    }).formatToParts(new Date()).forEach(function (part) {
      map[part.type] = part.value;
    });

    return map.year + '-' + map.month + '-' + map.day + ' ' + map.hour + ':' + map.minute;
  }

  function dimPastEvents(element, events, timeZone) {
    const now = nowText(timeZone);
    const past = new Set();
    events.forEach(function (event) {
      const end = normalizeEventDateTime(event.end, true);
      if (end && end < now) {
        past.add(String(event.id));
      }
    });

    element.querySelectorAll('.sx__event[data-event-id]').forEach(function (eventElement) {
      eventElement.classList.toggle(
        'quarto-schedulex-event-before-now',
        past.has(eventElement.getAttribute('data-event-id'))
      );
    });
  }

  // Schedule-X creates new event elements whenever the view or the date changes
  function setupPastEventDimming(element, events, timeZone) {
    const update = function () {
      dimPastEvents(element, events, timeZone);
    };
    update();

    const observer = new MutationObserver(update);
    observer.observe(element, { childList: true, subtree: true });

    const timer = setInterval(function () {
      if (element.isConnected) {
        update();
      } else {
        observer.disconnect();
        clearInterval(timer);
      }
    }, 60000);
  }

  // Give the event popup the border color of the event that opened it
  function setupModalBorder(element) {
    let lastEvent = null;
    const remember = function (event) {
      const target = event.target instanceof Element && event.target.closest('.sx__event[data-event-id]');
      if (target) {
        lastEvent = target;
      }
    };
    element.addEventListener('click', remember, true);
    element.addEventListener('keydown', function (event) {
      if (event.key === 'Enter' || event.key === ' ') {
        remember(event);
      }
    }, true);

    new MutationObserver(function () {
      const modal = element.querySelector('.sx__event-modal-default.is-open');
      if (!modal || !lastEvent) {
        return;
      }
      const color = window.getComputedStyle(lastEvent).borderInlineStartColor;
      if (modal.style.getPropertyValue('--quarto-schedulex-modal-border-color') !== color) {
        modal.style.setProperty('--quarto-schedulex-modal-border-color', color);
      }
    }).observe(element, {
      childList: true,
      subtree: true,
      attributes: true,
      attributeFilter: ['class'],
    });
  }

  function pageTheme() {
    return document.body.classList.contains('quarto-dark') ? 'dark' : 'light';
  }

  function followPageTheme(element, calendar) {
    const observer = new MutationObserver(function () {
      if (!element.isConnected) {
        observer.disconnect();
      } else if (calendar.getTheme() !== pageTheme()) {
        calendar.setTheme(pageTheme());
      }
    });
    observer.observe(document.body, { attributes: true, attributeFilter: ['class'] });
  }

  // Schedule-X stores the colors as CSS variables for the whole page, so the
  // names must differ between calendars
  function scopeColorNames(id, calendars) {
    const scoped = {};
    Object.keys(calendars).forEach(function (key) {
      const name = String(calendars[key].colorName || key).replace(/[^\w-]/g, '-');
      scoped[key] = Object.assign({}, calendars[key], { colorName: id + '-' + name });
    });
    return scoped;
  }

  function showError(element, error) {
    const message = String((error && error.message) || error).replace(/^\[Schedule-X error\]:\s*/, '');
    const label = document.createElement('strong');
    label.textContent = 'Schedule-X Error:';
    element.className = 'quarto-schedulex-error';
    element.removeAttribute('style');
    element.replaceChildren(label, ' ' + message);
  }

  function render(element, settings, options) {
    try {
      const config = Object.assign({}, settings);
      const timeZone = config.timezone;
      delete config.timezone;
      // Stops here if the time zone is invalid, before anything is rendered
      nowText(timeZone);

      const followsPage = config.isDark === undefined;
      if (followsPage) {
        config.isDark = pageTheme() === 'dark';
      }
      if (config.calendars) {
        config.calendars = scopeColorNames(element.id, config.calendars);
      }
      config.views = config.views.map(function (view) {
        return window.SXCalendar[VIEWS[view]]();
      });

      const plugins = [window.SXCurrentTime.createCurrentTimePlugin()];
      if (options.tooltip) {
        plugins.push(window.SXEventModal.createEventModalPlugin());
      }

      const calendar = window.SXCalendar.createCalendar(config, plugins);
      calendar.render(element);

      if (followsPage) {
        followPageTheme(element, calendar);
      }
      if (options.tooltip) {
        setupModalBorder(element);
      }
      if (options.dimPastEvents) {
        setupPastEventDimming(element, config.events || [], timeZone);
      }
      return calendar;
    } catch (error) {
      showError(element, error);
    }
  }

  // Schedule-X uses its small-screen layout when the width is 0, as on a hidden
  // slide or tab, so rendering waits until the element is visible.
  // Returns a function that must be called before the element is removed
  function mount(id, settings, options) {
    const element = document.getElementById(id);
    if (!element) {
      return function () {};
    }

    let calendar = null;
    if (element.clientWidth > 0) {
      calendar = render(element, settings, options);
    }

    const observer = new ResizeObserver(function () {
      if (element.clientWidth > 0) {
        observer.disconnect();
        calendar = render(element, settings, options);
      }
    });
    if (element.clientWidth === 0) {
      observer.observe(element);
    }

    return function () {
      observer.disconnect();
      if (calendar) {
        calendar.destroy();
        calendar = null;
      }
    };
  }

  window.QuartoSchedulex = { mount: mount };
})();
