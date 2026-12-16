(function() {
  'use strict';

  var body = document.body;
  var openButton = document.querySelector('.mobile-menu-toggle');
  var backdrop = document.querySelector('.mobile-sidebar-backdrop');
  var mobileHeader = document.querySelector('.mobile-site-header');
  var sidebar = document.getElementById('header');
  var aboutCue = document.querySelector('[data-sidebar-about-cue]');
  var aboutCueButton = aboutCue ? aboutCue.querySelector('.sidebar-about-cue-button') : null;
  var aboutResetButton = document.querySelector('[data-sidebar-about-reset]');
  var desktopQuery = window.matchMedia('(min-width: 861px)');

  if (!openButton || !backdrop || !mobileHeader || !sidebar) {
    return;
  }

  var updateMobileHeaderHeight = function() {
    document.documentElement.style.setProperty('--tr-mobile-header-height', mobileHeader.offsetHeight + 'px');
  };

  var collapseAboutCue = function(resetScroll) {
    if (!aboutCue || body.classList.contains('sidebar-about-cue-collapsed')) {
      return;
    }

    body.classList.add('sidebar-about-cue-collapsed');
    document.documentElement.style.setProperty('--tr-sidebar-about-cue-offset', '0px');

    if (resetScroll) {
      requestAnimationFrame(function() {
        sidebar.scrollTop = 0;
      });
    }
  };

  var restoreAboutCue = function() {
    if (!aboutCue) {
      return;
    }

    sidebar.scrollTop = 0;
    body.classList.remove('sidebar-about-cue-collapsed');
    updateAboutCueOffset();
  };

  var updateAboutCueOffset = function() {
    if (!aboutCue) {
      return;
    }

    if (!desktopQuery.matches || body.classList.contains('sidebar-about-cue-collapsed')) {
      document.documentElement.style.setProperty('--tr-sidebar-about-cue-offset', '0px');
      return;
    }

    document.documentElement.style.setProperty('--tr-sidebar-about-cue-offset', '0px');

    requestAnimationFrame(function() {
      var cueRect = aboutCue.getBoundingClientRect();
      var sidebarRect = sidebar.getBoundingClientRect();
      var targetBottom = sidebarRect.top + sidebar.clientHeight - 34;
      var offset = Math.max(0, targetBottom - cueRect.bottom);

      document.documentElement.style.setProperty('--tr-sidebar-about-cue-offset', offset + 'px');
    });
  };

  var setOpen = function(isOpen) {
    body.classList.toggle('mobile-sidebar-open', isOpen);
    openButton.setAttribute('aria-expanded', isOpen ? 'true' : 'false');
  };

  openButton.addEventListener('click', function() {
    setOpen(!body.classList.contains('mobile-sidebar-open'));
  });

  backdrop.addEventListener('click', function() {
    setOpen(false);
    openButton.focus();
  });

  if (aboutCueButton) {
    aboutCueButton.addEventListener('click', function() {
      collapseAboutCue(false);
    });
  }

  if (aboutResetButton) {
    aboutResetButton.addEventListener('click', function() {
      restoreAboutCue();
      if (aboutCueButton) {
        aboutCueButton.focus();
      }
    });
  }

  // Any sidebar scroll activates the about cue (same as clicking it).
  sidebar.addEventListener('scroll', function() {
    if (desktopQuery.matches && sidebar.scrollTop > 0) {
      collapseAboutCue(true);
    }
  }, { passive: true });

  sidebar.addEventListener('click', function(event) {
    if (event.target.closest('a')) {
      setOpen(false);
    }
  });

  document.addEventListener('keydown', function(event) {
    if (event.key === 'Escape') {
      setOpen(false);
      openButton.focus();
    }
  });

  window.addEventListener('resize', function() {
    updateMobileHeaderHeight();
    updateAboutCueOffset();

    if (window.matchMedia('(min-width: 861px)').matches) {
      setOpen(false);
    }
  });

  if (desktopQuery.addEventListener) {
    desktopQuery.addEventListener('change', updateAboutCueOffset);
  } else if (desktopQuery.addListener) {
    desktopQuery.addListener(updateAboutCueOffset);
  }

  updateMobileHeaderHeight();
  updateAboutCueOffset();
  window.addEventListener('load', updateAboutCueOffset);
})();
