import SwiftUI
import UIKit
import WebKit

struct WebView: UIViewRepresentable {
    @ObservedObject var model: WebViewModel
    var adBlockEnabled: Bool

    func makeUIView(context: Context) -> WKWebView {
        let userContentController = WKUserContentController()
        userContentController.add(
            WeakScriptMessageHandler(delegate: context.coordinator),
            name: "themeColor"
        )
        userContentController.add(
            WeakScriptMessageHandler(delegate: context.coordinator),
            name: "adBlocked"
        )

        configureScripts(on: userContentController, adBlockEnabled: adBlockEnabled)

        let config = WKWebViewConfiguration()
        config.userContentController = userContentController
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.isElementFullscreenEnabled = true
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.websiteDataStore = .default()
        config.applicationNameForUserAgent = "Version/18.0 Mobile/15E148 Safari/604.1"

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = true
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator

        let refreshControl = UIRefreshControl()
        refreshControl.tintColor = UIColor(red: 235.0 / 255.0, green: 23.0 / 255.0, blue: 111.0 / 255.0, alpha: 1.0)
        refreshControl.addTarget(
            context.coordinator,
            action: #selector(Coordinator.handleRefresh(_:)),
            for: .valueChanged
        )
        webView.scrollView.refreshControl = refreshControl

        context.coordinator.adBlockEnabled = adBlockEnabled
        context.coordinator.bind(webView: webView, model: model)
        DispatchQueue.main.async {
            model.webView = webView
        }

        if adBlockEnabled {
            Self.compileAndAttachRules(to: userContentController) {
                webView.load(URLRequest(url: WebViewModel.homeURL))
            }
        } else {
            webView.load(URLRequest(url: WebViewModel.homeURL))
        }

        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        guard context.coordinator.adBlockEnabled != adBlockEnabled else { return }
        context.coordinator.adBlockEnabled = adBlockEnabled

        let controller = uiView.configuration.userContentController
        controller.removeAllUserScripts()
        controller.removeAllContentRuleLists()
        configureScripts(on: controller, adBlockEnabled: adBlockEnabled)

        if adBlockEnabled {
            Self.compileAndAttachRules(to: controller) {
                uiView.reload()
            }
        } else {
            uiView.reload()
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model, adBlockEnabled: adBlockEnabled)
    }

    private func configureScripts(on controller: WKUserContentController, adBlockEnabled: Bool) {
        if adBlockEnabled {
            controller.addUserScript(
                WKUserScript(
                    source: Self.adBlockerStartScript,
                    injectionTime: .atDocumentStart,
                    forMainFrameOnly: false
                )
            )
            controller.addUserScript(
                WKUserScript(
                    source: Self.adBlockerEndScript,
                    injectionTime: .atDocumentEnd,
                    forMainFrameOnly: true
                )
            )
        }
        controller.addUserScript(
            WKUserScript(
                source: Self.themeAndResponsiveScript,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            )
        )
    }

    // MARK: - Native WebKit Content Blocker Rules (No '|' alternation allowed by WebKit)

    private static let contentRuleListIdentifier = "HispaSexyAdBlocker_v2"

    private static let trustedThirdPartyScriptPrefixes = [
        "^https?://([^/]*\\.)?hispasexy\\.org/",
        "^https?://([^/]*\\.)?ajax\\.googleapis\\.com/",
        "^https?://([^/]*\\.)?cdnjs\\.cloudflare\\.com/",
        "^https?://([^/]*\\.)?cdn\\.jsdelivr\\.net/",
        "^https?://([^/]*\\.)?challenges\\.cloudflare\\.com/",
        "^https?://([^/]*\\.)?hcaptcha\\.com/",
        "^https?://([^/]*\\.)?recaptcha\\.net/",
        "^https?://([^/]*\\.)?gstatic\\.com/",
        "^https?://([^/]*\\.)?google\\.com/recaptcha/"
    ]

    private static let blockedBannerPrefixes = [
        "^https?://([^/]*\\.)?hispasexy\\.org/buttons/porngames",
        "^https?://([^/]*\\.)?hispasexy\\.org/buttons/spicybox",
        "^https?://([^/]*\\.)?hispasexy\\.org/buttons/pornjourney",
        "^https?://([^/]*\\.)?hispasexy\\.org/buttons/.*300\\.gif",
        "^https?://([^/]*\\.)?hispasexy\\.org/buttons/.*728\\.gif"
    ]

    private static let blockedAdDomains = [
        "wpadmngr.com", "adcdnx.com", "diagramjawlineunhappy.com", "pecannerous.com",
        "aj2532.bid", "trifledloto.com", "premiumvertising.com", "szicohcnf.com",
        "ldbjbcfwghpw.com", "d2j042cj1421wi.cloudfront.net", "exoclick.com",
        "realsrv.com", "magsrv.com", "tsyndicate.com", "juicyads.com",
        "trafficjunky.net", "trafficfactory.biz", "popads.net", "popcash.net",
        "propellerads.com", "hilltopads.net", "clickadu.com", "adsterra.com",
        "doubleclick.net", "googlesyndication.com", "googleadservices.com",
        "porngames.io", "porngames.tv", "spicy-box.com", "pornjourney.ai",
        "flirtbate.com", "clickmeporn.com", "mistrezz.ai", "peachi.ai",
        "redvideo.ai", "spicyranked.com", "razdevai.com", "allyourdolls.com",
        "crano.ai", "bunnyagent.com", "bongacams.com", "rabbitscams.sex",
        "maxmix.ai", "thepornmap.com", "jerkmate.com", "nsfw.tools",
        "bingoporno.com", "ghanahookup.com", "xporn-gifs.com", "mrlsexdoll.com",
        "rosetoyofficial-us.com"
    ]

    private static func buildContentRulesJSON() -> String? {
        var rules: [[String: Any]] = [
            [
                "trigger": [
                    "url-filter": ".*",
                    "load-type": ["third-party"],
                    "resource-type": ["script", "popup"],
                    "if-domain": ["*hispasexy.org"]
                ],
                "action": ["type": "block"]
            ]
        ]

        for prefix in trustedThirdPartyScriptPrefixes {
            rules.append([
                "trigger": [
                    "url-filter": prefix,
                    "if-domain": ["*hispasexy.org"]
                ],
                "action": ["type": "ignore-previous-rules"]
            ])
        }

        for bannerPrefix in blockedBannerPrefixes {
            rules.append([
                "trigger": ["url-filter": bannerPrefix],
                "action": ["type": "block"]
            ])
        }

        for domain in blockedAdDomains {
            let escaped = domain.replacingOccurrences(of: ".", with: "\\.")
            rules.append([
                "trigger": ["url-filter": "^https?://([^/]*\\.)?\(escaped)"],
                "action": ["type": "block"]
            ])
        }

        guard let data = try? JSONSerialization.data(withJSONObject: rules, options: []) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    private static func compileAndAttachRules(
        to controller: WKUserContentController,
        completion: @escaping () -> Void
    ) {
        guard let json = buildContentRulesJSON() else {
            completion()
            return
        }
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: contentRuleListIdentifier,
            encodedContentRuleList: json
        ) { ruleList, _ in
            DispatchQueue.main.async {
                if let ruleList {
                    controller.add(ruleList)
                }
                completion()
            }
        }
    }

    // MARK: - DOM & Popunder Blocker Scripts

    private static let adBlockerStartScript = """
    (function() {
        var ALLOWED_SCRIPT_HOSTS = [
            'hispasexy.org', 'ajax.googleapis.com', 'cdnjs.cloudflare.com',
            'cdn.jsdelivr.net', 'challenges.cloudflare.com', 'hcaptcha.com',
            'recaptcha.net', 'gstatic.com', 'google.com'
        ];

        function isAllowedScriptSrc(src) {
            if (!src) return true;
            var s = String(src).trim();
            if (s === '' || s.indexOf('blob:') === 0 || s.indexOf('data:') === 0) return true;
            if (s.indexOf('/') === 0 && s.indexOf('//') !== 0) return true;
            try {
                var u = new URL(s, location.href);
                var host = u.hostname.toLowerCase();
                for (var i = 0; i < ALLOWED_SCRIPT_HOSTS.length; i++) {
                    var allowed = ALLOWED_SCRIPT_HOSTS[i];
                    if (host === allowed || host.endsWith('.' + allowed)) return true;
                }
                return false;
            } catch (e) {
                return false;
            }
        }

        try {
            window.open = function() { return null; };
        } catch (e) {}

        // Block dynamically inserted third-party ad/popunder <script> tags (e.g. wpadmngr, adcdnx)
        try {
            var origAppend = Node.prototype.appendChild;
            Node.prototype.appendChild = function(node) {
                if (node && node.tagName === 'SCRIPT' && node.src && !isAllowedScriptSrc(node.src)) {
                    return node;
                }
                return origAppend.call(this, node);
            };
            var origInsertBefore = Node.prototype.insertBefore;
            Node.prototype.insertBefore = function(node, ref) {
                if (node && node.tagName === 'SCRIPT' && node.src && !isAllowedScriptSrc(node.src)) {
                    return node;
                }
                return origInsertBefore.call(this, node, ref);
            };
        } catch (e) {}

        var hideCSS = [
            'ins, #banner, #banner-img { display: none !important; }',
            'a[href*="porngames."], a[href*="spicy-box."], a[href*="pornjourney."], a[href*="flirtbate."], a[href*="clickmeporn."], a[href*="mistrezz."], a[href*="peachi."], a[href*="redvideo."], a[href*="spicyranked."], a[href*="razdevai."], a[href*="allyourdolls."], a[href*="crano."], a[href*="bunnyagent."], a[href*="bongacams."], a[href*="rabbitscams."], a[href*="maxmix."], a[href*="thepornmap."], a[href*="jerkmate."], a[href*="nsfw.tools"], a[href*="bingoporno."], a[href*="ghanahookup."], a[href*="xporn-gifs."], a[href*="mrlsexdoll."], a[href*="rosetoyofficial"] { display: none !important; }',
            'img[src*="/buttons/porngames"], img[src*="/buttons/spicybox"], img[src*="/buttons/pornjourney"], img[src*="300.gif"], img[src*="728.gif"] { display: none !important; }'
        ].join('\\n');

        var style = document.createElement('style');
        style.id = 'hs-adblock-css';
        style.textContent = hideCSS;
        (document.head || document.documentElement).appendChild(style);
    })();
    """

    private static let adBlockerEndScript = """
    (function() {
        var AD_HOSTS = [
            'porngames.', 'spicy-box.', 'pornjourney.', 'flirtbate.', 'clickmeporn.',
            'mistrezz.', 'peachi.', 'redvideo.', 'spicyranked.', 'razdevai.',
            'allyourdolls.', 'crano.', 'bunnyagent.', 'bongacams.', 'rabbitscams.',
            'maxmix.', 'thepornmap.', 'jerkmate.', 'nsfw.tools', 'bingoporno.',
            'ghanahookup.', 'xporn-gifs.', 'mrlsexdoll.', 'rosetoyofficial',
            'wpadmngr.com', 'adcdnx.com', 'diagramjawlineunhappy.com', 'pecannerous.com',
            'aj2532.bid', 'trifledloto.com', 'premiumvertising.com', 'szicohcnf.com',
            'ldbjbcfwghpw.com', 'exoclick.com', 'realsrv.com', 'magsrv.com', 'tsyndicate.com'
        ];

        function isAdHref(href) {
            if (!href) return false;
            var lower = href.toLowerCase();
            for (var i = 0; i < AD_HOSTS.length; i++) {
                if (lower.indexOf(AD_HOSTS[i]) !== -1) return true;
            }
            return false;
        }

        function isExternalSponsorLink(a) {
            var h = a.getAttribute('href') || '';
            if (h.indexOf('http') !== 0 && h.indexOf('//') !== 0) return false;
            var lower = h.toLowerCase();
            if (lower.indexOf('hispasexy.org') !== -1) return false;
            if (lower.indexOf('twitter.com/hispasexy') !== -1) return false;
            if (lower.indexOf('x.com/hispasexy') !== -1) return false;
            return true;
        }

        function notifyRemoved(count) {
            if (count > 0 && window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.adBlocked) {
                window.webkit.messageHandlers.adBlocked.postMessage(count);
            }
        }

        function cleanAds() {
            var removed = 0;

            document.querySelectorAll('ins, script[src*="wpadmngr"], script[src*="adcdnx"], script[src*="trifledloto"], script[src*="pecannerous"], script[src*="aj2532"], script[src*="diagramjawlineunhappy"]').forEach(function(el) {
                el.remove();
                removed++;
            });

            document.querySelectorAll('div, table').forEach(function(box) {
                if (!box.parentNode) return;
                if (box.closest('#delform, .thread, .post, blockquote')) return;
                var style = box.getAttribute('style') || '';
                var cls = box.className || '';
                var text = (box.innerText || '').trim();

                // Sponsored links box (multiple external target=_blank links and no board links)
                var links = box.querySelectorAll('a[href]');
                var externalTargetBlank = 0;
                var adLinks = 0;
                var hasBoardLink = false;
                links.forEach(function(a) {
                    var h = a.getAttribute('href') || '';
                    if (isAdHref(h)) adLinks++;
                    if (isExternalSponsorLink(a) && (a.getAttribute('target') || '').indexOf('blank') !== -1) externalTargetBlank++;
                    if (h.indexOf('/reglas/') !== -1 || h.indexOf('/mx/') !== -1 || h.indexOf('/ar/') !== -1 || h.indexOf('/movil/') !== -1) hasBoardLink = true;
                });

                if (!hasBoardLink && (adLinks >= 2 || externalTargetBlank >= 3)) {
                    if (text.length < 900) {
                        box.remove();
                        removed++;
                        return;
                    }
                }

                // Banner wrapper containing "Anúnciate" / "Advertise on Hispasexy" or banner GIFs
                var hasAdvertiseLink = false;
                box.querySelectorAll('a[href*="/contacto/"]').forEach(function(a) {
                    var t = (a.textContent || '').toLowerCase();
                    if (t.indexOf('anúnciate') !== -1 || t.indexOf('advertise') !== -1) {
                        hasAdvertiseLink = true;
                    }
                });

                var hasAdBanner = false;
                box.querySelectorAll('a[href], img[src]').forEach(function(el) {
                    var val = el.getAttribute('href') || el.getAttribute('src') || '';
                    if (isAdHref(val) || val.indexOf('porngames') !== -1 || val.indexOf('spicybox') !== -1 || val.indexOf('pornjourney') !== -1) {
                        hasAdBanner = true;
                    }
                });

                if (box.tagName === 'DIV' && (hasAdvertiseLink || (hasAdBanner && (style.indexOf('300px') !== -1 || style.indexOf('728px') !== -1 || style.indexOf('900px') !== -1 || cls.indexOf('moculto') !== -1 || cls.indexOf('mvisible') !== -1)))) {
                    if (text.length < 350) {
                        box.remove();
                        removed++;
                        return;
                    }
                }
            });

            // Remove stray ad banners/links outside user posts
            document.querySelectorAll('a[href]').forEach(function(a) {
                if (a.closest('blockquote, .postMessage, .postbody')) return;
                if (isAdHref(a.getAttribute('href'))) {
                    var parent = a.parentElement;
                    a.remove();
                    removed++;
                    if (parent && parent.tagName === 'DIV' && parent.children.length === 0 && (parent.textContent || '').trim() === '') {
                        parent.remove();
                    }
                }
            });

            // Remove banner images inside /buttons/ except site logos
            document.querySelectorAll('img[src*="/buttons/"]').forEach(function(img) {
                if (img.closest('blockquote, .postMessage, .postbody')) return;
                var src = (img.getAttribute('src') || '').toLowerCase();
                if (src.indexOf('hispasexy.png') === -1 && src.indexOf('sexychan.png') === -1) {
                    var wrapper = img.closest('a') || img;
                    var parentDiv = wrapper.parentElement;
                    wrapper.remove();
                    removed++;
                    if (parentDiv && parentDiv.tagName === 'DIV' && parentDiv.children.length === 0 && (parentDiv.textContent || '').trim() === '') {
                        parentDiv.remove();
                    }
                }
            });

            // Remove invisible full-screen fixed click-jacking overlays
            document.querySelectorAll('body > div, body > a, body > iframe').forEach(function(el) {
                if (el.id === 'banner' || el.className === 'navbar-mobile') return;
                var cs = getComputedStyle(el);
                if (cs.position === 'fixed') {
                    var z = parseInt(cs.zIndex, 10) || 0;
                    var rect = el.getBoundingClientRect();
                    if (z >= 999 && rect.width >= window.innerWidth * 0.8 && rect.height >= window.innerHeight * 0.8 && (el.innerText || '').trim() === '') {
                        el.remove();
                        removed++;
                    }
                }
            });

            notifyRemoved(removed);
        }

        cleanAds();
        window.addEventListener('load', cleanAds);

        if (typeof MutationObserver !== 'undefined' && document.body) {
            var cleanTimer = null;
            var adObserver = new MutationObserver(function() {
                clearTimeout(cleanTimer);
                cleanTimer = setTimeout(cleanAds, 120);
            });
            adObserver.observe(document.body, { childList: true, subtree: true });
        }
    })();
    """

    private static let themeAndResponsiveScript = """
    (function() {
        function injectResponsiveFix() {
            if (!document.head || document.getElementById('hs-ios-responsive-fix')) {
                return;
            }
            var style = document.createElement('style');
            style.id = 'hs-ios-responsive-fix';
            style.textContent = [
                'table[width="990"] { width: 100% !important; max-width: 100% !important; }',
                'img, video { max-width: 100%; }',
                'input, select, textarea { font-size: max(16px, 1em); }'
            ].join('\\n');
            document.head.appendChild(style);
        }

        function reportTheme() {
            if (!document.body || !window.webkit || !window.webkit.messageHandlers || !window.webkit.messageHandlers.themeColor) {
                return;
            }
            var bg = getComputedStyle(document.body).backgroundColor;
            if (!bg || bg === 'rgba(0, 0, 0, 0)' || bg === 'transparent') {
                bg = getComputedStyle(document.documentElement).backgroundColor;
            }
            if (bg && bg !== 'rgba(0, 0, 0, 0)' && bg !== 'transparent') {
                window.webkit.messageHandlers.themeColor.postMessage(bg);
            }
        }

        injectResponsiveFix();
        reportTheme();
        window.addEventListener('load', reportTheme);

        if (typeof MutationObserver !== 'undefined') {
            var themeTimer = null;
            var scheduleThemeReport = function() {
                clearTimeout(themeTimer);
                themeTimer = setTimeout(reportTheme, 100);
            };
            var observer = new MutationObserver(scheduleThemeReport);
            if (document.head) {
                observer.observe(document.head, { childList: true, subtree: true, attributes: true });
            }
            if (document.body) {
                observer.observe(document.body, { attributes: true, attributeFilter: ['class', 'style'] });
            }
        }
    })();
    """

    final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
        weak var delegate: WKScriptMessageHandler?

        init(delegate: WKScriptMessageHandler) {
            self.delegate = delegate
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            delegate?.userContentController(userContentController, didReceive: message)
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler, WKDownloadDelegate {
        weak var webView: WKWebView?
        var adBlockEnabled: Bool
        private weak var model: WebViewModel?
        private var observations: [NSKeyValueObservation] = []
        private var downloadDestinations: [ObjectIdentifier: URL] = [:]

        private static let blockedAdHostFragments = [
            "porngames.", "spicy-box.", "pornjourney.", "flirtbate.", "clickmeporn.",
            "mistrezz.", "peachi.", "redvideo.", "spicyranked.", "razdevai.",
            "allyourdolls.", "crano.", "bunnyagent.", "bongacams.", "rabbitscams.",
            "maxmix.", "thepornmap.", "jerkmate.", "nsfw.tools", "bingoporno.",
            "ghanahookup.", "xporn-gifs.", "mrlsexdoll.", "rosetoyofficial",
            "wpadmngr.com", "adcdnx.com", "diagramjawlineunhappy.com", "pecannerous.com",
            "aj2532.bid", "trifledloto.com", "premiumvertising.com", "szicohcnf.com",
            "ldbjbcfwghpw.com", "exoclick.com", "realsrv.com", "magsrv.com",
            "tsyndicate.com", "juicyads.com", "trafficjunky.net", "popads.net",
            "popcash.net", "propellerads.com", "hilltopads.net", "clickadu.com", "adsterra.com"
        ]

        init(model: WebViewModel, adBlockEnabled: Bool) {
            self.model = model
            self.adBlockEnabled = adBlockEnabled
        }

        deinit {
            observations.forEach { $0.invalidate() }
        }

        func bind(webView: WKWebView, model: WebViewModel) {
            self.webView = webView
            self.model = model
            observations.forEach { $0.invalidate() }

            observations = [
                webView.observe(\.estimatedProgress, options: [.new]) { [weak model] view, _ in
                    Task { @MainActor in
                        model?.progress = view.estimatedProgress
                    }
                },
                webView.observe(\.isLoading, options: [.new]) { [weak model] view, _ in
                    Task { @MainActor in
                        model?.isLoading = view.isLoading
                    }
                },
                webView.observe(\.canGoBack, options: [.new]) { [weak model] view, _ in
                    Task { @MainActor in
                        model?.canGoBack = view.canGoBack
                    }
                },
                webView.observe(\.canGoForward, options: [.new]) { [weak model] view, _ in
                    Task { @MainActor in
                        model?.canGoForward = view.canGoForward
                    }
                },
                webView.observe(\.url, options: [.new]) { [weak model] view, _ in
                    Task { @MainActor in
                        model?.currentURL = view.url
                    }
                },
                webView.observe(\.title, options: [.new]) { [weak model] view, _ in
                    Task { @MainActor in
                        if let title = view.title, !title.isEmpty {
                            model?.pageTitle = title
                        }
                    }
                }
            ]
        }

        @objc func handleRefresh(_ sender: UIRefreshControl) {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            Task { @MainActor in
                model?.loadErrorMessage = nil
            }
            webView?.reload()
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            if message.name == "adBlocked", let count = message.body as? Int, count > 0 {
                Task { @MainActor in
                    model?.blockedAdsCount += count
                }
                return
            }

            guard message.name == "themeColor", let rawColor = message.body as? String else {
                return
            }
            guard let (color, isDark) = Self.parseCSSColor(rawColor) else {
                return
            }
            Task { @MainActor in
                model?.backgroundColor = color
                model?.isDarkTheme = isDark
            }
        }

        private static func isBlockedAdURL(_ url: URL) -> Bool {
            let absolute = url.absoluteString.lowercased()
            return blockedAdHostFragments.contains { absolute.contains($0) }
        }

        private static func parseCSSColor(_ css: String) -> (Color, Bool)? {
            let trimmed = css.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let openIdx = trimmed.firstIndex(of: "("),
                  let closeIdx = trimmed.lastIndex(of: ")"),
                  openIdx < closeIdx else {
                return nil
            }
            let inner = trimmed[trimmed.index(after: openIdx)..<closeIdx]
            let parts = inner
                .split(separator: ",")
                .compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard parts.count >= 3 else {
                return nil
            }
            if parts.count >= 4, parts[3] <= 0.01 {
                return nil
            }

            let r = min(max(parts[0] / 255.0, 0), 1)
            let g = min(max(parts[1] / 255.0, 0), 1)
            let b = min(max(parts[2] / 255.0, 0), 1)
            let luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
            return (Color(red: r, green: g, blue: b), luminance < 0.5)
        }

        // MARK: - WKNavigationDelegate

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            guard webView == self.webView else { return }
            Task { @MainActor in
                model?.loadErrorMessage = nil
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            webView.scrollView.refreshControl?.endRefreshing()
            guard webView == self.webView else { return }
            Task { @MainActor in
                model?.loadErrorMessage = nil
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            webView.scrollView.refreshControl?.endRefreshing()
            handleNavigationError(error, for: webView)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            webView.scrollView.refreshControl?.endRefreshing()
            handleNavigationError(error, for: webView)
        }

        private func handleNavigationError(_ error: Error, for webView: WKWebView) {
            guard webView == self.webView else { return }
            let nsError = error as NSError
            if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
                return
            }
            // Ignore WebKit policy/content-blocker interruptions (102 = policy change, 104 = content blocker)
            if nsError.domain == "WebKitErrorDomain" && (nsError.code == 102 || nsError.code == 104) {
                return
            }
            if let failingURL = nsError.userInfo[NSURLErrorFailingURLErrorKey] as? URL,
               Self.isBlockedAdURL(failingURL) {
                return
            }
            Task { @MainActor in
                model?.loadErrorMessage = error.localizedDescription
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let targetURL = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            let scheme = targetURL.scheme?.lowercased() ?? ""
            if scheme != "http" && scheme != "https" && scheme != "about" && scheme != "blob" && scheme != "data" {
                UIApplication.shared.open(targetURL)
                decisionHandler(.cancel)
                return
            }

            if adBlockEnabled && Self.isBlockedAdURL(targetURL) {
                Task { @MainActor in
                    model?.blockedAdsCount += 1
                }
                decisionHandler(.cancel)
                return
            }

            // Block script-initiated main-frame redirects away from hispasexy.org
            if adBlockEnabled,
               navigationAction.targetFrame?.isMainFrame == true,
               navigationAction.navigationType == .other,
               let host = targetURL.host?.lowercased(),
               !host.hasSuffix("hispasexy.org"),
               (scheme == "http" || scheme == "https"),
               webView.url?.host?.lowercased().hasSuffix("hispasexy.org") == true {
                Task { @MainActor in
                    model?.blockedAdsCount += 1
                }
                decisionHandler(.cancel)
                return
            }

            if navigationAction.shouldPerformDownload {
                decisionHandler(.download)
                return
            }

            decisionHandler(.allow)
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationResponse: WKNavigationResponse,
            decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
        ) {
            if !navigationResponse.canShowMIMEType {
                decisionHandler(.download)
                return
            }
            decisionHandler(.allow)
        }

        func webView(
            _ webView: WKWebView,
            navigationAction: WKNavigationAction,
            didBecome download: WKDownload
        ) {
            download.delegate = self
        }

        func webView(
            _ webView: WKWebView,
            navigationResponse: WKNavigationResponse,
            didBecome download: WKDownload
        ) {
            download.delegate = self
        }

        // MARK: - WKDownloadDelegate

        func download(
            _ download: WKDownload,
            decideDestinationUsing response: URLResponse,
            suggestedFilename: String,
            completionHandler: @escaping (URL?) -> Void
        ) {
            let safeName = suggestedFilename.isEmpty ? "archivo" : suggestedFilename
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathComponent(safeName)
            try? FileManager.default.createDirectory(
                at: destination.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            downloadDestinations[ObjectIdentifier(download)] = destination
            completionHandler(destination)
        }

        func downloadDidFinish(_ download: WKDownload) {
            let key = ObjectIdentifier(download)
            guard let fileURL = downloadDestinations.removeValue(forKey: key) else { return }
            Task { @MainActor in
                model?.shareItem = ShareableFileItem(url: fileURL)
            }
        }

        func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
            downloadDestinations.removeValue(forKey: ObjectIdentifier(download))
        }

        // MARK: - WKUIDelegate

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            guard navigationAction.targetFrame == nil else {
                return nil
            }

            if adBlockEnabled {
                if navigationAction.navigationType != .linkActivated {
                    Task { @MainActor in
                        model?.blockedAdsCount += 1
                    }
                    return nil
                }
                if let url = navigationAction.request.url, Self.isBlockedAdURL(url) {
                    Task { @MainActor in
                        model?.blockedAdsCount += 1
                    }
                    return nil
                }
            }

            if navigationAction.navigationType == .linkActivated,
               let host = navigationAction.request.url?.host?.lowercased(),
               host.hasSuffix("hispasexy.org") {
                webView.load(navigationAction.request)
                return nil
            }

            let popup = WKWebView(frame: .zero, configuration: configuration)
            popup.allowsBackForwardNavigationGestures = true
            popup.navigationDelegate = self
            popup.uiDelegate = self
            Task { @MainActor in
                model?.popupItem = PopupWebViewItem(webView: popup)
            }
            return popup
        }

        func webViewDidClose(_ webView: WKWebView) {
            Task { @MainActor in
                if model?.popupItem?.webView == webView {
                    model?.popupItem = nil
                }
            }
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptAlertPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping () -> Void
        ) {
            if adBlockEnabled && !frame.isMainFrame {
                completionHandler()
                return
            }
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
                completionHandler()
            })
            presentAlert(alert, onUnavailable: completionHandler)
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptConfirmPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping (Bool) -> Void
        ) {
            if adBlockEnabled && !frame.isMainFrame {
                completionHandler(false)
                return
            }
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Cancelar", style: .cancel) { _ in
                completionHandler(false)
            })
            alert.addAction(UIAlertAction(title: "Aceptar", style: .default) { _ in
                completionHandler(true)
            })
            presentAlert(alert) {
                completionHandler(false)
            }
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptTextInputPanelWithPrompt prompt: String,
            defaultText: String?,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping (String?) -> Void
        ) {
            if adBlockEnabled && !frame.isMainFrame {
                completionHandler(nil)
                return
            }
            let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
            alert.addTextField { textField in
                textField.text = defaultText
            }
            alert.addAction(UIAlertAction(title: "Cancelar", style: .cancel) { _ in
                completionHandler(nil)
            })
            alert.addAction(UIAlertAction(title: "Aceptar", style: .default) { _ in
                completionHandler(alert.textFields?.first?.text)
            })
            presentAlert(alert) {
                completionHandler(nil)
            }
        }

        private func presentAlert(_ alert: UIAlertController, onUnavailable: () -> Void) {
            let keyWindow = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap(\.windows)
                .first(where: \.isKeyWindow)
            guard var topController = keyWindow?.rootViewController else {
                onUnavailable()
                return
            }
            while let presented = topController.presentedViewController {
                topController = presented
            }
            topController.present(alert, animated: true)
        }
    }
}

struct PopupWebViewSheet: View {
    let item: PopupWebViewItem
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            PopupWebViewRepresentable(webView: item.webView)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(item.webView.url?.host ?? "Ventana")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Cerrar") {
                            onClose()
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        if let url = item.webView.url {
                            Button {
                                UIApplication.shared.open(url)
                            } label: {
                                Image(systemName: "safari")
                            }
                        }
                    }
                }
        }
    }
}

private struct PopupWebViewRepresentable: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView {
        webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
