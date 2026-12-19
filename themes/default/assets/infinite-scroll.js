(function() {
  'use strict';

  var state = window.__marmaladeInfiniteScrollState || (window.__marmaladeInfiniteScrollState = {
    observer: null,
    status: null,
    sentinel: null,
    appended: []
  });

  var abandonInfiniteScroll = function() {
    document.documentElement.classList.remove('infinite-scroll-active');
  };

  var removeNode = function(node) {
    if (node && node.parentNode) {
      node.parentNode.removeChild(node);
    }
  };

  var teardown = function(restoreAppended) {
    if (state.observer) {
      state.observer.disconnect();
      state.observer = null;
    }

    document.querySelectorAll('.infinite-scroll-status, .infinite-scroll-sentinel').forEach(removeNode);
    state.status = null;
    state.sentinel = null;

    if (restoreAppended) {
      document.querySelectorAll('[data-infinite-scroll-appended]').forEach(removeNode);
    }
    state.appended = [];
  };

  var boot = function() {
    teardown(false);

    // Config lives on window across Turbo visits. Tag archives also have
    // #nav-below, so a stale home config must not boot infinite scroll there.
    if (!document.body || !document.body.classList.contains('home')) {
      abandonInfiniteScroll();
      return;
    }

    var config = window.marmaladeInfiniteScroll;
    var initialHasMore = config && (config.hasMore === true || config.hasMore === '1' || config.hasMore === 1 || config.hasMore === 'true');

    if (!config || !initialHasMore || !('IntersectionObserver' in window) || !window.fetch || !window.URLSearchParams) {
      abandonInfiniteScroll();
      return;
    }

    var content = document.getElementById('content');
    var nav = document.getElementById('nav-below') || document.querySelector('.posts-navigation');

    if (!content || !nav || !nav.parentNode) {
      abandonInfiniteScroll();
      return;
    }

    var offset = parseInt(config.offset, 10) || 0;
    var perPage = parseInt(config.perPage, 10) || 3;
    var hasMore = initialHasMore;
    var isLoading = false;

    document.documentElement.classList.add('infinite-scroll-active');

    state.status = document.createElement('p');
    state.status.className = 'infinite-scroll-status';
    state.status.setAttribute('role', 'status');
    state.status.setAttribute('aria-live', 'polite');
    state.status.hidden = true;

    state.sentinel = document.createElement('div');
    state.sentinel.className = 'infinite-scroll-sentinel';
    state.sentinel.setAttribute('aria-hidden', 'true');

    nav.parentNode.insertBefore(state.status, nav);
    nav.parentNode.insertBefore(state.sentinel, nav);

    var setStatus = function(text) {
      if (!state.status) {
        return;
      }
      state.status.textContent = text;
      state.status.hidden = !text;
    };

    var appendPosts = function(html) {
      var container = document.createElement('div');
      container.innerHTML = html;
      Array.prototype.slice.call(container.children).forEach(function(node) {
        node.setAttribute('data-infinite-scroll-appended', 'true');
        state.appended.push(node);
        nav.parentNode.insertBefore(node, state.status);
      });
    };

    var stopLoading = function() {
      hasMore = false;
      setStatus('');

      if (state.observer) {
        state.observer.disconnect();
        state.observer = null;
      }

      removeNode(state.sentinel);
      state.sentinel = null;
    };

    var restoreFallbackNavigation = function() {
      document.documentElement.classList.remove('infinite-scroll-active');
      stopLoading();
    };

    var loadMorePosts = function() {
      if (isLoading || !hasMore) {
        return;
      }

      isLoading = true;
      setStatus(config.loadingText || 'Loading more posts…');

      var url = new URL(config.feedUrl, window.location.origin);
      url.searchParams.set('offset', String(offset));
      url.searchParams.set('per_page', String(perPage));

      fetch(url.toString(), {
        credentials: 'same-origin',
        headers: { 'Accept': 'application/json' }
      })
        .then(function(response) {
          if (!response.ok) {
            throw new Error('Unable to load posts.');
          }
          return response.json();
        })
        .then(function(data) {
          if (!data) {
            throw new Error('Unable to load posts.');
          }

          if (data.html) {
            appendPosts(data.html);
          }

          offset = parseInt(data.next_offset, 10) || offset;
          hasMore = Boolean(data.has_more);

          if (!hasMore) {
            stopLoading();
            return;
          }

          setStatus('');
        })
        .catch(function() {
          restoreFallbackNavigation();
        })
        .finally(function() {
          isLoading = false;
        });
    };

    state.observer = new IntersectionObserver(function(entries) {
      if (entries.some(function(entry) { return entry.isIntersecting; })) {
        loadMorePosts();
      }
    }, {
      rootMargin: '600px 0px'
    });

    state.observer.observe(state.sentinel);
  };

  window.__marmaladeInfiniteScrollBoot = boot;

  if (!window.__marmaladeInfiniteScrollUi) {
    window.__marmaladeInfiniteScrollUi = true;

    // Snapshot the server-rendered first page, not posts appended after scroll.
    document.addEventListener('turbo:before-cache', function() {
      teardown(true);
    });

    document.addEventListener('turbo:before-render', function(event) {
      var newBody = event.detail && event.detail.newBody;
      var homeFeed = newBody && newBody.classList.contains('home') && newBody.querySelector('#nav-below, .posts-navigation');
      document.documentElement.classList.toggle('infinite-scroll-active', Boolean(homeFeed));
      if (!homeFeed) {
        window.marmaladeInfiniteScroll = null;
      }
    });

    document.addEventListener('turbo:load', function() {
      if (window.__marmaladeInfiniteScrollBoot) {
        window.__marmaladeInfiniteScrollBoot();
      }
    });
  }

  boot();
})();
