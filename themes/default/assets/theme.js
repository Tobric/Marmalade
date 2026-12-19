(function() {
  'use strict';

  var desktopQuery = window.matchMedia('(min-width: 861px)');
  var listeners = null;

  var resetAboutCueState = function(root) {
    var body = root || document.body;
    if (!body) {
      return;
    }

    body.classList.remove('sidebar-about-cue-collapsed');
    body.classList.remove('mobile-sidebar-open');
    var header = body.querySelector ? body.querySelector('#header') : document.getElementById('header');
    if (header) {
      header.scrollTop = 0;
    }
    var openButton = body.querySelector ? body.querySelector('.mobile-menu-toggle') : document.querySelector('.mobile-menu-toggle');
    if (openButton) {
      openButton.setAttribute('aria-expanded', 'false');
    }
  };

  var init = function() {
    if (listeners) {
      listeners.abort();
    }
    listeners = new AbortController();
    var signal = listeners.signal;

    var body = document.body;
    var openButton = document.querySelector('.mobile-menu-toggle');
    var backdrop = document.querySelector('.mobile-sidebar-backdrop');
    var mobileHeader = document.querySelector('.mobile-site-header');
    var sidebar = document.getElementById('header');
    var aboutCue = document.querySelector('[data-sidebar-about-cue]');
    var aboutCueButton = aboutCue ? aboutCue.querySelector('.sidebar-about-cue-button') : null;
    var aboutResetButton = document.querySelector('[data-sidebar-about-reset]');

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
    };

    var setOpen = function(isOpen) {
      body.classList.toggle('mobile-sidebar-open', isOpen);
      openButton.setAttribute('aria-expanded', isOpen ? 'true' : 'false');
    };

    openButton.addEventListener('click', function() {
      setOpen(!body.classList.contains('mobile-sidebar-open'));
    }, { signal: signal });

    backdrop.addEventListener('click', function() {
      setOpen(false);
      openButton.focus();
    }, { signal: signal });

    if (aboutCueButton) {
      aboutCueButton.addEventListener('click', function() {
        collapseAboutCue(false);
      }, { signal: signal });
    }

    if (aboutResetButton) {
      aboutResetButton.addEventListener('click', function() {
        restoreAboutCue();
        if (aboutCueButton) {
          aboutCueButton.focus();
        }
      }, { signal: signal });
    }

    // Any sidebar scroll activates the about cue (same as clicking it).
    sidebar.addEventListener('scroll', function() {
      if (desktopQuery.matches && sidebar.scrollTop > 0) {
        collapseAboutCue(true);
      }
    }, { passive: true, signal: signal });

    // CSS-first hide uses display:none on #sidebar, so cue-mode #header no
    // longer overflows and the scroll activator never fires. Wheel over the
    // sidebar still expands About, and preventDefault stops the main column
    // from scrolling instead.
    sidebar.addEventListener('wheel', function(event) {
      if (!aboutCue || !desktopQuery.matches) {
        return;
      }
      if (body.classList.contains('sidebar-about-cue-collapsed')) {
        return;
      }
      if (event.ctrlKey || event.deltaY <= 0) {
        return;
      }

      event.preventDefault();
      collapseAboutCue(false);
    }, { passive: false, signal: signal });

    sidebar.addEventListener('click', function(event) {
      if (event.target.closest('a')) {
        setOpen(false);
      }
    }, { signal: signal });

    document.addEventListener('keydown', function(event) {
      if (event.key === 'Escape') {
        setOpen(false);
        openButton.focus();
      }
    }, { signal: signal });

    window.addEventListener('resize', function() {
      updateMobileHeaderHeight();

      if (window.matchMedia('(min-width: 861px)').matches) {
        setOpen(false);
      }
    }, { signal: signal });

    updateMobileHeaderHeight();
  };

  if (!window.__marmaladeThemeUi) {
    window.__marmaladeThemeUi = true;

    // Turbo snapshot/preview must not revive an opened About pane, or cue-mode
    // pages flash the hidden sidebar HTML and then hide it again.
    document.addEventListener('turbo:before-cache', function() {
      resetAboutCueState(document.body);
    });

    document.addEventListener('turbo:before-render', function(event) {
      if (event.detail && event.detail.newBody) {
        resetAboutCueState(event.detail.newBody);
      }
    });

    document.addEventListener('turbo:load', init);
  }

  init();
})();
