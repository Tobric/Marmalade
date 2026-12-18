(function() {
  'use strict';

  var config = window.marmaladeInfiniteScroll;
  var initialHasMore = config && (config.hasMore === true || config.hasMore === '1' || config.hasMore === 1 || config.hasMore === 'true');

  var abandonInfiniteScroll = function() {
    document.documentElement.classList.remove('infinite-scroll-active');
  };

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
  var status = document.createElement('p');
  var sentinel = document.createElement('div');
  var observer;

  // Class is usually set in <head> for first paint; keep idempotent here.
  document.documentElement.classList.add('infinite-scroll-active');

  status.className = 'infinite-scroll-status';
  status.setAttribute('role', 'status');
  status.setAttribute('aria-live', 'polite');
  status.hidden = true;

  sentinel.className = 'infinite-scroll-sentinel';
  sentinel.setAttribute('aria-hidden', 'true');

  nav.parentNode.insertBefore(status, nav);
  nav.parentNode.insertBefore(sentinel, nav);

  var setStatus = function(text) {
    status.textContent = text;
    status.hidden = !text;
  };

  var appendPosts = function(html) {
    var container = document.createElement('div');
    container.innerHTML = html;
    Array.prototype.slice.call(container.children).forEach(function(node) {
      nav.parentNode.insertBefore(node, status);
    });
  };

  var stopLoading = function() {
    hasMore = false;
    setStatus('');

    if (observer) {
      observer.disconnect();
    }

    if (sentinel.parentNode) {
      sentinel.parentNode.removeChild(sentinel);
    }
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

  observer = new IntersectionObserver(function(entries) {
    if (entries.some(function(entry) { return entry.isIntersecting; })) {
      loadMorePosts();
    }
  }, {
    rootMargin: '600px 0px'
  });

  observer.observe(sentinel);
})();
