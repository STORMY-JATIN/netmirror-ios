(function () {
    // Only run ad/popup guards and player hooks on NetMirror / player origins.
    // Never interfere with unrelated third-party frames (e.g. login/verification widgets).
    var h = (location.hostname || "").toLowerCase();
    var isTarget = (
        h === "net11.cc" || h.endsWith(".net11.cc") ||
        h === "net89.cc" || h.endsWith(".net89.cc")
    );
    if (!isTarget) return;

    if (window.__nmHooked) return;
    window.__nmHooked = true;

    // Populated/kept in sync with AppConfig.swift and Resources/adblock_rules.json
    var bad = [
        "whos.amung.us", "histats.com", "i0.wp.com", "statcounter.com",
        "c.statcounter.com", "hotjar.com", "clarity.ms",
        "monetag.com", "publishers.monetag.com", "propellerads.com",
        "adsterra.com", "popads.net", "popcash.net", "oadz.com",
        "adservice.google.com", "googleadservices.com",
        "googlesyndication.com", "doubleclick.net", "adnxs.com", "pubmatic.com",
        "rubiconproject.com", "criteo.com", "outbrain.com", "taboola.com",
        "amazon-adsystem.com", "cdn.ampproject.org",
        "refpa.com", "refpa.top", "referair.com", "refpa32010.com",
        "go.bestgames.com", "bestgames.com", "slots.guru",
        "mobidetects.store"
    ];
    var allow = [
        "net11.cc", "net89.cc", "imgcdn.kim", "freecdn4.top",
        ".jwpcdn.com", "jwpltx.com", "jwplayer.com"
    ];
    var patterns = [
        "^refpa\\d+\\.(?:com|top|xyz|org|net)$",
        "(?:^|\\.)refpa[a-z0-9]*\\.(?:com|top|xyz)$",
        "^(?:go|click|track|trk|redirect|rd)\\.bestgames\\.com$"
    ];
    var hostSet = new Set(bad);

    function hostOf(u) {
        try { return new URL(String(u), location.href).hostname.toLowerCase(); } catch (e) { return ""; }
    }
    function matchesPattern(h) {
        for (var pi = 0; pi < patterns.length; pi++) {
            try { if (new RegExp(patterns[pi]).test(h)) return true; } catch (e) {}
        }
        return false;
    }
    function isBad(u) {
        var h = hostOf(u);
        if (!h) return false;
        for (var k = 0; k < allow.length; k++) {
            var a = allow[k];
            if (a.charAt(0) === ".") {
                if (h === a.slice(1) || h.endsWith(a)) return false;
            } else if (h === a || h.endsWith("." + a)) {
                return false;
            }
        }
        var p = h;
        while (p) {
            if (hostSet.has(p)) return true;
            var dot = p.indexOf(".");
            if (dot < 0) break;
            p = p.slice(dot + 1);
        }
        return matchesPattern(h);
    }

    function sendStream(src) {
        if (!src || !window.__nmNativePlayerEnabled) return;
        var s = String(src);
        if (!s || s.startsWith("blob:") || s.startsWith("data:")) return;
        try { s = new URL(s, location.href).href; } catch (e) {}
        if (!/^https?:\/\//i.test(s)) return;
        if (window.__nmLastSrc === s && (Date.now() - (window.__nmLastTs || 0)) < 2500) return;
        window.__nmLastSrc = s;
        window.__nmLastTs = Date.now();
        try {
            if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.nmPlay) {
                window.webkit.messageHandlers.nmPlay.postMessage({
                    src: s,
                    referer: location.href,
                    title: document.title || "NetMirror",
                    cookie: document.cookie || "",
                    userAgent: navigator.userAgent || ""
                });
            }
        } catch (e) {}
    }

    function isMediaUrl(u) {
        if (!u) return false;
        var s = String(u);
        return /\.(?:m3u8|mp4)(?:[?#]|$)/i.test(s);
    }

    // 1) fetch: empty 200 for ad hosts + sniff media playlists
    var of = window.fetch;
    window.fetch = function (u, o) {
        var urlStr = (u && u.url) ? u.url : u;
        if (isBad(urlStr)) {
            return Promise.resolve(new Response("", {
                status: 200,
                headers: { "content-type": "text/plain" }
            }));
        }
        return of.apply(this, arguments);
    };

    // 2) XHR: empty 200 stub for ad hosts
    var ox = XMLHttpRequest.prototype.open;
    var osend = XMLHttpRequest.prototype.send;
    XMLHttpRequest.prototype.open = function (m, u) {
        this.__nmBlocked = isBad(String(u));
        return ox.apply(this, arguments);
    };
    XMLHttpRequest.prototype.send = function () {
        if (this.__nmBlocked) {
            try {
                var x = this;
                Object.defineProperty(x, "responseText", { get: function () { return ""; } });
                Object.defineProperty(x, "status", { get: function () { return 200; } });
                Object.defineProperty(x, "readyState", { get: function () { return 4; } });
                setTimeout(function () {
                    x.onreadystatechange && x.onreadystatechange();
                    x.onload && x.onload();
                    x.onloadend && x.onloadend();
                }, 0);
            } catch (e) {}
            return;
        }
        return osend.apply(this, arguments);
    };

    // 3) DOM node guard for ad scripts/frames/images/links
    var _append = Element.prototype.appendChild;
    var _insert = Element.prototype.insertBefore;
    function blockedNode(n) {
        if (!n || !n.tagName) return false;
        var src = n.src || n.href || (n.getAttribute && n.getAttribute("src")) || "";
        if (!src) return false;
        var t = n.tagName.toUpperCase();
        if (t !== "SCRIPT" && t !== "IFRAME" && t !== "IMG" && t !== "LINK") return false;
        return isBad(src);
    }
    Element.prototype.appendChild = function (n) {
        if (blockedNode(n)) return n;
        return _append.apply(this, arguments);
    };
    Element.prototype.insertBefore = function (n, ref) {
        if (blockedNode(n)) return n;
        return _insert.apply(this, arguments);
    };

    // 4) Popup suppression
    var _open = window.open;
    window.open = function (u) {
        if (u && isBad(u)) return null;
        return null;
    };

    // 5) Block anchor clicks aimed at ad hosts
    document.addEventListener("click", function (e) {
        var a = e.target && e.target.closest ? e.target.closest("a") : null;
        if (a) {
            var href = a.getAttribute("href") || "";
            if (href && isBad(href)) {
                e.preventDefault();
                e.stopPropagation();
            }
        }
    }, true);

    // 6) Consent/banner SDK cleanup
    var SDK_SELECTORS = [
        "#onetrust-banner-sdk", "#onetrust-consent-sdk", "#onetrust-pc-sdk",
        ".onetrust-banner-sdk", ".ot-sdk-container", "#ot-sdk-btn",
        "#cookiebanner", ".cookie-banner", "#consent-banner"
    ];
    function wipeSdk() {
        try {
            for (var i = 0; i < SDK_SELECTORS.length; i++) {
                var el = document.querySelector(SDK_SELECTORS[i]);
                if (el && el.parentNode) el.parentNode.removeChild(el);
            }
        } catch (e) {}
    }

    // 7) Floating promo / push overlay sweeper (ported from nmweb.py)
    var ALLOW_FIXED = /^(jw|player|video|volume|\.jw-)/i;
    var PUSH_TEXT = /big\s*win|cashe?d?\s*out|gates\s+of\s+olympus|jackpot|play\s+now\s*[!]|your\s+turn|spin\s+to\s+win|casino/i;

    function isPushNode(n) {
        if (!n || n.nodeType !== 1) return false;
        var id = n.id || "";
        var cls = (n.className && String(n.className)) || "";
        try {
            if (n.closest("#jw, #player, .jwplayer, video, .jw-")) return false;
        } catch (e) {}
        if (ALLOW_FIXED.test(id) || ALLOW_FIXED.test(cls)) return false;

        var text = (n.innerText || "").trim();
        if (text && PUSH_TEXT.test(text) && text.length < 600) return true;
        if (/(?:^|_|-)(advert|ad-|ads-|promo|banner|push-?pop|notif-pop|floating-ad|pops?)(?:_|-|$)/i.test(id + " " + cls)) {
            if (/(advert|ads-|promo|push|floating|pop)/i.test(id + " " + cls) && !/player|jw/i.test(id + " " + cls)) {
                return true;
            }
        }
        try {
            var st = getComputedStyle(n);
            var r = n.getBoundingClientRect();
            if (st.position === "fixed" && r.width > 0 && r.height > 0) {
                var vw = window.innerWidth, vh = window.innerHeight;
                var right = vw - r.right, bottom = vh - r.bottom;
                if (r.top > vh * 0.45 && right < vw * 0.45 && bottom < vh * 0.35 && right < vw * 0.5) {
                    return true;
                }
            }
        } catch (e) {}
        return false;
    }

    // Guard: don't run aggressive DOM/overlay sweeps on challenge/interstitial pages
    function isChallengePage() {
        var t = (document.title || "").toLowerCase();
        if (t.indexOf("just a moment") >= 0 || t.indexOf("verify") >= 0) return true;
        if (document.querySelector(".cf-turnstile, #challenge-form, #cf-wrapper, iframe[src*='challenges.cloudflare.com']")) return true;
        return false;
    }

    function sweeper() {
        if (isChallengePage()) return;
        wipeSdk();
        try {
            var all = document.querySelectorAll("*");
            for (var i = 0; i < all.length; i++) {
                var el = all[i];
                if (!el || el === document.body || el === document.documentElement) continue;
                if (el.parentNode && isPushNode(el)) {
                    el.parentNode.removeChild(el);
                }
            }
        } catch (e) {}
    }

    document.addEventListener("DOMContentLoaded", sweeper);
    setTimeout(sweeper, 1500);
    setTimeout(sweeper, 5000);
    try {
        new MutationObserver(function () { sweeper(); })
            .observe(document.documentElement, { childList: true, subtree: true });
    } catch (e) {}

    // 9) JWPlayer 8.x stream interception
    function grabJW() {
        try {
            var jw = window.jwplayer;
            if (!jw) return null;
            var inst = jw();
            if (!inst) return null;
            var pl = inst.getPlaylist && inst.getPlaylist();
            var item = pl && pl[0];
            var src = item && (item.file || (item.sources && item.sources[0] && item.sources[0].file));
            return src ? String(src) : null;
        } catch (e) { return null; }
    }

    function armJW() {
        try {
            var inst = window.jwplayer();
            if (!inst) return false;
            inst.on("play", function () {
                var src = grabJW();
                if (src) {
                    sendStream(src);
                    if (window.__nmNativePlayerEnabled) {
                        try { inst.pause(true); } catch (e) {}
                    }
                }
            });
            return true;
        } catch (e) { return false; }
    }

    var tries = 0;
    var timer = setInterval(function () {
        tries++;
        if (window.jwplayer && armJW()) {
            clearInterval(timer);
            window.__nmArmed = true;
        } else if (tries > 60) {
            clearInterval(timer);
        }
    }, 500);

    // Fallback: native <video> play listener when JWPlayer wrapper isn't exposed directly
    document.addEventListener("play", function (e) {
        var v = e.target;
        if (!v || v.tagName !== "VIDEO") return;
        var src = v.currentSrc || v.src || "";
        if (isMediaUrl(src)) {
            sendStream(src);
            if (window.__nmNativePlayerEnabled) {
                try { v.pause(); } catch (err) {}
            }
        }
    }, true);
})();
