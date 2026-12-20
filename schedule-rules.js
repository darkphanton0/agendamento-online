(function(global){
  'use strict';

  function overlaps(start, duration, otherStart, otherDuration){
    return start < otherStart + otherDuration && otherStart < start + duration;
  }

  function generateStarts(opening, closing, duration, interval){
    if (!Number.isInteger(opening) || !Number.isInteger(closing) ||
        !Number.isInteger(duration) || !Number.isInteger(interval) ||
        duration <= 0 || interval <= 0 || closing <= opening){
      return [];
    }
    const starts = [];
    for (let start = opening; start + duration <= closing; start += interval){
      starts.push(start);
    }
    return starts;
  }

  function isAligned(start, opening, interval){
    return Number.isInteger(start) && Number.isInteger(opening) &&
      Number.isInteger(interval) && interval > 0 &&
      start >= opening && (start - opening) % interval === 0;
  }

  global.atelieScheduleRules = Object.freeze({ overlaps, generateStarts, isAligned });
})(window);
