(function () {

  function normalizeEventDateTime(value, isEnd) {
    if (!value && value !== 0) {
      return null;
    }

    const text = String(value).trim();
    if (/^\d{4}-\d{2}-\d{2}$/.test(text)) {
      return text + (isEnd ? ' 23:59' : ' 00:00');
    }

    const match = text.match(/^(\d{4}-\d{2}-\d{2})[ T](\d{2}:\d{2})/);
    if (match) {
      return match[1] + ' ' + match[2];
    }

    return null;
  }

  function nowInTimezoneText(timeZone) {
    const parts = new Intl.DateTimeFormat('en-CA', {
      timeZone: timeZone || 'UTC',
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit',
      hour12: false,
    }).formatToParts(new Date());

    const map = {};
    parts.forEach(function (part) {
      if (part.type !== 'literal') {
        map[part.type] = part.value;
      }
    });

    return map.year + '-' + map.month + '-' + map.day + ' ' + map.hour + ':' + map.minute;
  }

  function applyPastEventDimming(calendarElement, config) {
    if (!calendarElement) {
      return;
    }

    const nowText = nowInTimezoneText(config.timezone || 'UTC');
    const dimById = {};

    (config.events || []).forEach(function (event) {
      if (!event || event.id === undefined || event.id === null) {
        return;
      }

      const startText = normalizeEventDateTime(event.start, false);
      const endText = normalizeEventDateTime(event.end, true);
      if (!startText || !endText) {
        return;
      }

      const isOverlappingNow = startText <= nowText && nowText <= endText;
      const isPast = endText < nowText;
      dimById[String(event.id)] = isPast && !isOverlappingNow;
    });

    const eventElements = calendarElement.querySelectorAll('.sx__event[data-event-id]');
    eventElements.forEach(function (eventEl) {
      const eventId = eventEl.getAttribute('data-event-id');
      if (dimById[eventId]) {
        eventEl.classList.add('schedulex-event-before-now');
      } else {
        eventEl.classList.remove('schedulex-event-before-now');
      }
    });
  }

  function applyModalBorderColor(modalElement, eventElement) {
    if (!modalElement) {
      return;
    }

    if (!(eventElement instanceof Element)) {
      modalElement.style.removeProperty('--schedulex-event-modal-border-color');
      return;
    }

    const styles = window.getComputedStyle(eventElement);
    const borderColor = styles.borderLeftColor;
    const backgroundColor = styles.backgroundColor;
    const color = borderColor && borderColor !== 'rgba(0, 0, 0, 0)'
      ? borderColor
      : backgroundColor;

    if (color && color !== 'rgba(0, 0, 0, 0)') {
      modalElement.style.setProperty('--schedulex-event-modal-border-color', color);
    } else {
      modalElement.style.removeProperty('--schedulex-event-modal-border-color');
    }
  }

  window.SchedulexRuntime = window.SchedulexRuntime || {};
  window.SchedulexRuntime.setupPastEventDimming = function (calendarElement, config) {
    if (!calendarElement) {
      return;
    }

    if (calendarElement.__schedulexDimmingInterval) {
      clearInterval(calendarElement.__schedulexDimmingInterval);
    }

    applyPastEventDimming(calendarElement, config);
    setTimeout(function () {
      applyPastEventDimming(calendarElement, config);
    }, 500);

    calendarElement.__schedulexDimmingInterval = setInterval(function () {
      applyPastEventDimming(calendarElement, config);
    }, 60000);
  };

  window.SchedulexRuntime.setupEventModalEnhancements = function (calendarElement, config) {
    if (!calendarElement) {
      return;
    }

    if (calendarElement.__schedulexModalEnhancementCleanup) {
      calendarElement.__schedulexModalEnhancementCleanup();
    }

    let lastEventId = null;
    let lastEventElement = null;
    const rememberEventId = function (target) {
      if (!(target instanceof Element)) {
        return;
      }

      const eventElement = target.closest('.sx__event[data-event-id]');
      if (eventElement) {
        lastEventId = eventElement.getAttribute('data-event-id');
        lastEventElement = eventElement;
      }
    };

    const clickHandler = function (event) {
      rememberEventId(event.target);
    };

    const keyHandler = function (event) {
      if (event.key === 'Enter' || event.key === ' ') {
        rememberEventId(event.target);
      }
    };

    const observer = new MutationObserver(function () {
      const modalElement = calendarElement.querySelector('.sx__event-modal.sx__event-modal-default');
      if (!modalElement || !modalElement.classList.contains('is-open') || !lastEventId) {
        return;
      }

      applyModalBorderColor(modalElement, lastEventElement);
    });

    calendarElement.addEventListener('click', clickHandler, true);
    calendarElement.addEventListener('keydown', keyHandler, true);
    observer.observe(calendarElement, {
      childList: true,
      subtree: true,
      attributes: true,
      attributeFilter: ['class'],
    });

    calendarElement.__schedulexModalEnhancementCleanup = function () {
      calendarElement.removeEventListener('click', clickHandler, true);
      calendarElement.removeEventListener('keydown', keyHandler, true);
      observer.disconnect();
    };
  };
})();