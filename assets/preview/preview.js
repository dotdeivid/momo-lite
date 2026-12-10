/* Momo Lite preview: markdown-it + KaTeX + highlight.js + DOMPurify, exposed as window.momo. */
(function () {
  'use strict';

  var content = null;
  var md = null;
  var activeQuery = '';
  var hits = [];
  var current = -1;

  // Posts a JSON message to Flutter's `Momo` channel; silently no-ops elsewhere (print WebView).
  function post(obj) {
    try {
      if (window.Momo && window.Momo.postMessage) window.Momo.postMessage(JSON.stringify(obj));
    } catch (e) { /* ignore */ }
  }

  function getContent() {
    if (!content) content = document.getElementById('content');
    return content;
  }

  function escapeHtml(s) {
    return String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
  }

  // ---------- Heading slugs (GitHub / VS Code style) ----------
  function slugify(text) {
    return String(text).trim().toLowerCase()
      .replace(/[^\p{L}\p{N}\p{M}\s_-]/gu, '')
      .replace(/\s/g, '-');
  }

  function inlineText(token) {
    if (!token || !token.children) return token ? token.content : '';
    var out = '';
    token.children.forEach(function (c) {
      if (c.type === 'text' || c.type === 'code_inline') out += c.content;
      else if (c.type === 'softbreak' || c.type === 'hardbreak') out += ' ';
      else if (c.type === 'image') out += c.content;
    });
    return out;
  }

  // ---------- Small LRU (highlight output) ----------
  function makeLru(limit) {
    var map = new Map();
    return {
      get: function (k) {
        if (!map.has(k)) return undefined;
        var v = map.get(k);
        map.delete(k);
        map.set(k, v);
        return v;
      },
      set: function (k, v) {
        map.delete(k);
        map.set(k, v);
        if (map.size > limit) map.delete(map.keys().next().value);
      }
    };
  }
  var highlightCache = makeLru(200);

  // ---------- markdown-it setup ----------
  function buildMd() {
    var m = window.markdownit({
      html: true,
      linkify: true,
      typographer: false,
      highlight: function (code, lang) {
        try {
          if (window.hljs && lang && window.hljs.getLanguage(lang)) {
            var key = lang + '\u0000' + code;
            var cached = highlightCache.get(key);
            if (cached !== undefined) return cached;
            var html = window.hljs.highlight(code, { language: lang, ignoreIllegals: true }).value;
            highlightCache.set(key, html);
            return html;
          }
        } catch (e) { /* fall through to plain text */ }
        return '';
      }
    });
    // Avoid turning "file.md" or "foo.py" into links via fuzzy TLD matching.
    if (m.linkify && m.linkify.set) m.linkify.set({ fuzzyLink: false });

    if (window.markdownitTaskLists) m.use(window.markdownitTaskLists, { enabled: true, label: false });
    if (window.markdownitFootnote) m.use(window.markdownitFootnote);

    if (window.texmath && window.katex) {
      m.use(window.texmath, {
        engine: window.katex,
        delimiters: 'dollars',
        katexOptions: { throwOnError: false, output: 'html', strict: 'ignore' }
      });
      var kopts = { throwOnError: false, output: 'html', strict: 'ignore' };
      var mathCache = Object.create(null);
      var renderMath = function (tex, display) {
        var key = (display ? 'D' : 'I') + tex;
        var hit = mathCache[key];
        if (hit !== undefined) return hit;
        var out;
        try {
          out = window.katex.renderToString(tex, Object.assign({ displayMode: display }, kopts));
        } catch (e) {
          out = '<span class="katex-error">' + escapeHtml(tex) + '</span>';
        }
        mathCache[key] = out;
        return out;
      };
      m.renderer.rules.math_inline = function (t, i) { return renderMath(t[i].content, false); };
      m.renderer.rules.math_inline_double = function (t, i) { return renderMath(t[i].content, true); };
      m.renderer.rules.math_block = function (t, i) {
        var line = t[i].map ? ' data-line="' + t[i].map[0] + '"' : '';
        return '<div class="math-block"' + line + '>' + renderMath(t[i].content, true) + '</div>\n';
      };
      m.renderer.rules.math_block_eqno = m.renderer.rules.math_block;
    }

    // Code fences: add the hljs class and data-line on <pre>.
    var defaultFence = m.renderer.rules.fence;
    m.renderer.rules.fence = function (tokens, idx, options, env, self) {
      var tok = tokens[idx];
      var lang = (tok.info || '').trim().split(/\s+/)[0].toLowerCase();
      tok.attrJoin('class', 'hljs');
      var html = defaultFence(tokens, idx, options, env, self);
      if (tok.map) html = html.replace(/^<pre/, '<pre data-line="' + tok.map[0] + '"');
      return html;
    };

    // Tables inside a horizontally scrollable wrapper.
    m.renderer.rules.table_open = function (tokens, idx, options, env, self) {
      return '<div class="table-wrap">' + self.renderToken(tokens, idx, options);
    };
    m.renderer.rules.table_close = function (tokens, idx, options, env, self) {
      return self.renderToken(tokens, idx, options) + '</div>';
    };

    // Core rule: data-line on block tokens (like VS Code) and heading ids.
    m.core.ruler.push('momo_lines_and_ids', function (state) {
      var used = {};
      var toks = state.tokens;
      for (var i = 0; i < toks.length; i++) {
        var t = toks[i];
        if (t.map && t.block && (t.nesting === 1 || t.type === 'hr' || t.type === 'code_block') &&
            t.type !== 'fence' && t.level >= 0) {
          t.attrSet('data-line', String(t.map[0]));
        }
        if (t.type === 'heading_open') {
          var base = slugify(inlineText(toks[i + 1]));
          var slug = base, n = 0;
          while (Object.prototype.hasOwnProperty.call(used, slug)) { n++; slug = base + '-' + n; }
          used[slug] = true;
          t.attrSet('id', slug);
        }
      }
    });

    // GitHub alerts (> [!NOTE]) and Obsidian callouts (> [!warning] Custom title), rendered
    // as <div class="markdown-alert markdown-alert-note">. Obsidian's extra types map to the
    // five GitHub styles; any other marker stays a plain quote.
    m.core.ruler.push('momo_alerts', function (state) {
      var toks = state.tokens;
      for (var i = 0; i < toks.length; i++) {
        if (toks[i].type !== 'blockquote_open') continue;
        var p = toks[i + 1], inl = toks[i + 2];
        if (!p || p.type !== 'paragraph_open' || !inl || inl.type !== 'inline') continue;
        var mm = /^\[!([A-Za-z]+)\][-+]?[ \t]*([^\n]*)(?:\n|$)/.exec(inl.content);
        if (!mm) continue;
        var kind = alertKind(mm[1]);
        if (!kind) continue;
        var customTitle = mm[2].trim();
        // Find the matching close.
        var depth = 0, close = -1;
        for (var j = i; j < toks.length; j++) {
          if (toks[j].type === 'blockquote_open') depth++;
          else if (toks[j].type === 'blockquote_close' && --depth === 0) { close = j; break; }
        }
        if (close < 0) continue;
        // Drop the marker line from the paragraph.
        inl.content = inl.content.slice(mm[0].length);
        var ch = inl.children || [];
        var cut = 0;
        while (cut < ch.length && ch[cut].type !== 'softbreak' && ch[cut].type !== 'hardbreak') cut++;
        inl.children = ch.slice(cut + 1);
        var removed = 0;
        if (!inl.content.trim()) { toks.splice(i + 1, 3); removed = 3; close -= 3; }
        toks[i].tag = 'div';
        toks[i].attrJoin('class', 'markdown-alert markdown-alert-' + kind);
        toks[close].tag = 'div';
        var title = new state.Token('html_block', '', 0);
        title.content = '<p class="markdown-alert-title">' + ALERT_ICONS[kind] +
          (customTitle ? escapeHtml(customTitle) : ALERT_TITLES[kind]) + '</p>\n';
        toks.splice(i + 1, 0, title);
      }
    });
    return m;
  }

  var ALERT_TITLES = { note: 'Note', tip: 'Tip', important: 'Important', warning: 'Warning', caution: 'Caution' };
  // Obsidian callout types, folded into the five GitHub styles.
  var ALERT_ALIASES = {
    info: 'note', abstract: 'note', summary: 'note', tldr: 'note', todo: 'note', example: 'note', quote: 'note', cite: 'note',
    hint: 'tip', success: 'tip', check: 'tip', done: 'tip',
    question: 'important', help: 'important', faq: 'important',
    attention: 'warning',
    danger: 'caution', error: 'caution', failure: 'caution', fail: 'caution', missing: 'caution', bug: 'caution'
  };
  function alertKind(marker) {
    var k = marker.toLowerCase();
    return Object.prototype.hasOwnProperty.call(ALERT_TITLES, k) ? k : (ALERT_ALIASES[k] || null);
  }
  var SVG_OPEN = '<svg class="alert-icon" viewBox="0 0 16 16" width="16" height="16" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">';
  var ALERT_ICONS = {
    note: SVG_OPEN + '<circle cx="8" cy="8" r="6.5"/><path d="M8 7.2V11M8 4.8v.01"/></svg>',
    tip: SVG_OPEN + '<path d="M8 1.5a4.5 4.5 0 0 0-2.5 8.2V11h5V9.7A4.5 4.5 0 0 0 8 1.5zM6.5 13.5h3M7 15h2"/></svg>',
    important: SVG_OPEN + '<path d="M2 2.5h12v8H9.5L6 13.5v-3H2zM8 4.8v2.4M8 8.8v.01"/></svg>',
    warning: SVG_OPEN + '<path d="M8 1.8 14.8 13.6H1.2zM8 6.3v3.5M8 11.8v.01"/></svg>',
    caution: SVG_OPEN + '<path d="M5.2 1.5h5.6l3.7 3.7v5.6l-3.7 3.7H5.2l-3.7-3.7V5.2zM8 4.8v3.8M8 10.8v.01"/></svg>'
  };
  var COPY_ICON = '<svg viewBox="0 0 16 16" width="16" height="16" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="5.5" y="5.5" width="8" height="8" rx="1.5"/><path d="M10.5 5.5V4A1.5 1.5 0 0 0 9 2.5H4A1.5 1.5 0 0 0 2.5 4v5A1.5 1.5 0 0 0 4 10.5h1.5"/></svg>';

  // ---------- Front matter ----------
  // Replace the front matter block with blank lines so source line numbers stay valid.
  function stripFrontMatter(src) {
    var re = /^---[ \t]*\r?\n[\s\S]*?\r?\n(?:---|\.\.\.)[ \t]*(?:\r?\n|$)/;
    var m = re.exec(src);
    if (!m) return src;
    var lines = m[0].split('\n').length - 1;
    var blank = '';
    for (var i = 0; i < lines; i++) blank += '\n';
    return blank + src.slice(m[0].length);
  }

  // Remote media (http(s) or protocol-relative) is dropped: opening a note must not fire
  // tracking pixels. Local images arrive as relative paths / data URLs and are unaffected.
  var REMOTE = /^\s*(?:https?:)?\/\//i;
  var REMOTE_CSS = /url\(\s*['"]?\s*(?:https?:)?\/\//i;
  var hookInstalled = false;

  function blockRemote(node) {
    if (!node.getAttribute) return;
    var blocked = false;
    ['src', 'poster', 'data'].forEach(function (a) {
      var v = node.getAttribute(a);
      if (v !== null && REMOTE.test(v)) { node.removeAttribute(a); blocked = true; }
    });
    var set = node.getAttribute('srcset');
    if (set !== null && /(?:^|,)\s*(?:https?:)?\/\//i.test(set)) { node.removeAttribute('srcset'); blocked = true; }
    var tag = node.nodeName.toLowerCase();
    if (tag === 'image' || tag === 'use' || tag === 'feimage') {
      ['href', 'xlink:href'].forEach(function (a) {
        var v = node.getAttribute(a);
        if (v !== null && REMOTE.test(v)) { node.removeAttribute(a); blocked = true; }
      });
    }
    var style = node.getAttribute('style');
    if (style !== null && REMOTE_CSS.test(style)) { node.removeAttribute('style'); blocked = true; }
    if (blocked) node.setAttribute('data-momo-blocked', 'remote');
  }

  function sanitize(html) {
    if (!window.DOMPurify) throw new Error('DOMPurify not available');
    if (!hookInstalled) {
      window.DOMPurify.addHook('afterSanitizeAttributes', blockRemote);
      hookInstalled = true;
    }
    // Forms and <style> could navigate the preview away or restyle the app from a file.
    return window.DOMPurify.sanitize(html, {
      ADD_ATTR: ['target'],
      FORBID_TAGS: ['form', 'style'],
      FORBID_ATTR: ['formaction'],
    });
  }

  function toHtml(markdown) {
    if (!md) md = buildMd();
    return md.render(stripFrontMatter(String(markdown == null ? '' : markdown)));
  }

  // ---------- Search ----------
  function post_search() {
    post({ type: 'search', current: hits.length ? current + 1 : 0, total: hits.length });
  }

  function removeMarks() {
    var root = getContent();
    if (!root) return;
    var marks = root.querySelectorAll('mark.momo-hit');
    var parents = [];
    for (var i = 0; i < marks.length; i++) {
      var mk = marks[i];
      var p = mk.parentNode;
      if (!p) continue;
      p.replaceChild(document.createTextNode(mk.textContent), mk);
      if (parents.indexOf(p) < 0) parents.push(p);
    }
    parents.forEach(function (p) { p.normalize(); });
    hits = [];
    current = -1;
  }

  function collectTextNodes(root) {
    var out = [];
    var walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT, null);
    var n;
    while ((n = walker.nextNode())) {
      var p = n.parentNode, skip = false;
      while (p && p !== root) {
        var tag = p.nodeName ? p.nodeName.toLowerCase() : '';
        if (tag === 'script' || tag === 'style' || tag === 'button' || tag === 'svg' || tag === 'annotation' || tag === 'textarea' ||
            (p.classList && (p.classList.contains('katex-mathml')))) { skip = true; break; }
        p = p.parentNode;
      }
      if (!skip && n.nodeValue) out.push(n);
    }
    return out;
  }

  function applySearch(query, scroll, keepIndex) {
    var prev = current;
    removeMarks();
    activeQuery = query || '';
    if (!activeQuery) { post_search(); return; }
    var root = getContent();
    var q = activeQuery.toLowerCase();
    collectTextNodes(root).forEach(function (node) {
      var text = node.nodeValue;
      var lower = text.toLowerCase();
      if (lower.length !== text.length) return; // case mapping changed length; skip safely
      var idx = lower.indexOf(q);
      if (idx < 0) return;
      var frag = document.createDocumentFragment();
      var last = 0;
      while (idx >= 0) {
        if (idx > last) frag.appendChild(document.createTextNode(text.slice(last, idx)));
        var mk = document.createElement('mark');
        mk.className = 'momo-hit';
        mk.textContent = text.slice(idx, idx + q.length);
        frag.appendChild(mk);
        hits.push(mk);
        last = idx + q.length;
        idx = lower.indexOf(q, last);
      }
      if (last < text.length) frag.appendChild(document.createTextNode(text.slice(last)));
      node.parentNode.replaceChild(frag, node);
    });
    if (hits.length) {
      current = keepIndex && prev >= 0 ? Math.min(prev, hits.length - 1) : 0;
      activate(scroll);
    }
    post_search();
  }

  function activate(scroll) {
    hits.forEach(function (h) { h.classList.remove('active'); });
    var el = hits[current];
    if (!el) return;
    el.classList.add('active');
    if (scroll) { suppressScroll(); el.scrollIntoView({ block: 'center', inline: 'nearest' }); }
  }

  // ---------- Scrolling / position ----------
  function scrollToLine(line) {
    var root = getContent();
    if (!root) return;
    line = Number(line) || 0;
    var els = root.querySelectorAll('[data-line]');
    var best = null, bestLine = -1;
    for (var i = 0; i < els.length; i++) {
      var l = parseInt(els[i].getAttribute('data-line'), 10);
      if (l <= line && l > bestLine) { best = els[i]; bestLine = l; }
    }
    var top = best ? best.getBoundingClientRect().top + window.pageYOffset : 0;
    suppressScroll();
    window.scrollTo(0, top);
  }

  function topLine() {
    var root = getContent();
    if (!root) return 0;
    var els = root.querySelectorAll('[data-line]');
    for (var i = 0; i < els.length; i++) {
      if (els[i].getBoundingClientRect().bottom > 0) {
        // Descend to the deepest block that is still (partly) visible.
        var cur = els[i];
        for (var k = i + 1; k < els.length && cur.contains(els[k]); k++) {
          if (els[k].getBoundingClientRect().bottom > 0) cur = els[k];
        }
        return parseInt(cur.getAttribute('data-line'), 10) || 0;
      }
    }
    return 0;
  }

  // ---------- Scroll direction (immersive reading) ----------
  var SCROLL_THRESHOLD = 24;
  var suppressUntil = 0;
  var scrollRef = 0;
  var lastDir = null;

  function suppressScroll() {
    suppressUntil = Date.now() + 300;
    scrollRef = window.pageYOffset || 0;
  }

  function onScroll() {
    var y = window.pageYOffset || 0;
    if (Date.now() < suppressUntil) { scrollRef = y; return; }
    if (y < SCROLL_THRESHOLD) {
      if (lastDir === 'down') { lastDir = 'up'; post({ type: 'scroll', dir: 'up' }); }
      scrollRef = y;
      return;
    }
    if (y - scrollRef > SCROLL_THRESHOLD) {
      if (lastDir !== 'down') { lastDir = 'down'; post({ type: 'scroll', dir: 'down' }); }
      scrollRef = y;
    } else if (scrollRef - y > SCROLL_THRESHOLD) {
      if (lastDir !== 'up') { lastDir = 'up'; post({ type: 'scroll', dir: 'up' }); }
      scrollRef = y;
    } else if (lastDir === 'down' && y > scrollRef) {
      scrollRef = y;
    } else if (lastDir === 'up' && y < scrollRef) {
      scrollRef = y;
    }
  }

  // ---------- Copy buttons ----------
  function addCopyButtons(root) {
    var pres = root.querySelectorAll('pre');
    for (var i = 0; i < pres.length; i++) {
      var pre = pres[i];
      if (!pre.querySelector('code')) continue;
      var wrap = document.createElement('div');
      wrap.className = 'code-block';
      pre.parentNode.insertBefore(wrap, pre);
      wrap.appendChild(pre);
      var btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'copy-btn';
      btn.setAttribute('aria-label', 'Copy code');
      btn.innerHTML = COPY_ICON;
      wrap.appendChild(btn);
    }
  }

  function copyText(text) {
    post({ type: 'copy', text: text });
    try {
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(text).catch(function () { /* ignore */ });
      }
    } catch (e) { /* ignore */ }
  }

  // ---------- Lightbox ----------
  var lightbox = null;
  function openLightbox(src) {
    closeLightbox();
    var box = document.createElement('div');
    box.className = 'momo-lightbox';
    lightbox = box;
    var img = document.createElement('img');
    img.src = src;
    box.appendChild(img);
    box.addEventListener('click', closeLightbox);
    document.body.appendChild(box);
  }
  function closeLightbox() {
    if (lightbox && lightbox.parentNode) lightbox.parentNode.removeChild(lightbox);
    lightbox = null;
  }

  // ---------- Events ----------
  function findAncestor(node, tag) {
    while (node && node.nodeType === 1) {
      if (node.nodeName.toLowerCase() === tag) return node;
      node = node.parentNode;
    }
    return null;
  }

  function onClick(ev) {
    var target = ev.target;
    var input = findAncestor(target, 'input');
    if (input && input.type === 'checkbox') {
      ev.preventDefault();
      // Read-only: task checkboxes show their state but never change it.
      return;
    }
    var cbtn = findAncestor(target, 'button');
    if (cbtn && cbtn.classList.contains('copy-btn')) {
      ev.preventDefault();
      var code = cbtn.parentNode.querySelector('pre code');
      copyText(code ? code.textContent : '');
      return;
    }
    var a = findAncestor(target, 'a');
    if (a) {
      var href = a.getAttribute('href');
      if (href === null) return;
      ev.preventDefault();
      if (href.charAt(0) === '#') {
        var id = href.slice(1), el = null;
        try { id = decodeURIComponent(id); } catch (e) { /* keep raw */ }
        if (id) el = document.getElementById(id);
        if (el) window.scrollTo(0, el.getBoundingClientRect().top + window.pageYOffset);
        else if (!id) window.scrollTo(0, 0);
        return;
      }
      post({ type: 'link', href: href });
      return;
    }
    var img = findAncestor(target, 'img');
    if (img && getContent() && getContent().contains(img)) {
      ev.preventDefault();
      openLightbox(img.currentSrc || img.src);
    }
  }

  // ---------- Public API ----------
  function quoteFamily(name) {
    var s = String(name == null ? '' : name).trim();
    if (!s) return '';
    if (/^(serif|sans-serif|monospace|system-ui|cursive|fantasy)$/i.test(s)) return s;
    if (/^['"]/.test(s) || s.indexOf(',') >= 0) return s;
    return "'" + s.replace(/'/g, '') + "'";
  }

  // ---- Relative images -----------------------------------------------------------------------
  // Relative image sources are resolved natively and injected as data URLs.
  var imageCache = {};
  var ABSOLUTE_SRC = /^(?:[a-z][a-z0-9+.-]*:|\/\/)/i;

  function relativeImages(root) {
    var out = [];
    [].forEach.call(root.querySelectorAll('img'), function (img) {
      var raw = img.getAttribute('data-momo-src') || img.getAttribute('src') || '';
      if (!raw || ABSOLUTE_SRC.test(raw)) return;
      img.setAttribute('data-momo-src', raw);
      if (imageCache[raw]) img.setAttribute('src', imageCache[raw]);
      else img.removeAttribute('src'); // avoid a broken file:// request
      if (out.indexOf(raw) === -1) out.push(raw);
    });
    return out;
  }

  function applyImages() {
    var root = getContent();
    if (!root) return;
    [].forEach.call(root.querySelectorAll('img[data-momo-src]'), function (img) {
      var url = imageCache[img.getAttribute('data-momo-src')];
      if (url) img.setAttribute('src', url);
    });
  }

  var momo = {
    setImages: function (map) {
      if (map) Object.keys(map).forEach(function (k) { imageCache[k] = map[k]; });
      applyImages();
    },

    resetImages: function () { imageCache = {}; },

    setTheme: function (vars, fonts, isDark) {
      var root = document.documentElement;
      if (vars) Object.keys(vars).forEach(function (k) { root.style.setProperty(k, vars[k]); });
      if (fonts) {
        if (fonts.body) root.style.setProperty('--font-body', quoteFamily(fonts.body));
        if (fonts.heading) root.style.setProperty('--font-heading', quoteFamily(fonts.heading));
        if (fonts.mono) root.style.setProperty('--font-mono', quoteFamily(fonts.mono));
      }
      root.setAttribute('data-dark', isDark ? 'true' : 'false');
    },

    render: function (markdown) {
      var root = getContent();
      if (!root) return;
      try {
        root.innerHTML = sanitize(toHtml(markdown));
      } catch (e) {
        var pre = document.createElement('pre');
        pre.className = 'momo-error';
        pre.textContent = String(markdown == null ? '' : markdown);
        root.innerHTML = '';
        root.appendChild(pre);
      }
      hits = [];
      current = -1;
      suppressScroll();
      addCopyButtons(root);
      var pending = relativeImages(root).filter(function (src) { return !imageCache[src]; });
      if (pending.length) post({ type: 'images', srcs: pending });
      if (activeQuery) applySearch(activeQuery, false, true);
    },

    scrollToLine: scrollToLine,
    topLine: topLine,

    search: function (query) {
      query = query == null ? '' : String(query);
      if (!query) { momo.clearSearch(); return; }
      applySearch(query, true, false);
    },

    searchStep: function (delta) {
      if (!hits.length) { post_search(); return; }
      current = ((current + (delta < 0 ? -1 : 1)) % hits.length + hits.length) % hits.length;
      activate(true);
      post_search();
    },

    clearSearch: function () {
      activeQuery = '';
      removeMarks();
      post({ type: 'search', current: 0, total: 0 });
    }
  };

  window.momo = momo;
  document.addEventListener('click', onClick, true);
  window.addEventListener('scroll', onScroll, { passive: true });

  function ready() {
    window.momoReady = true;
    post({ type: 'ready' });
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', ready);
  else ready();
})();
