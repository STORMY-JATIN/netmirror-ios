import SwiftUI

struct ContentView: View {
    @StateObject private var browser = WebBrowserState()

    var body: some View {
        ZStack {
            Color(red: 20/255, green: 20/255, blue: 20/255)
                .ignoresSafeArea()

            WebViewContainer(state: browser)
                .ignoresSafeArea(edges: .bottom)
                .safeAreaInset(edge: .top, spacing: 0) {
                    VStack(spacing: 0) {
                        topBar
                        Divider()
                            .background(Color.white.opacity(0.08))
                    }
                    .background(Color(red: 20/255, green: 20/255, blue: 20/255).ignoresSafeArea(edges: .top))
                }

            if browser.isLoading && !browser.adBlockReady {
                ProgressView("Loading rules…")
                    .tint(Color(red: 229/255, green: 9/255, blue: 20/255))
                    .foregroundColor(.white)
                    .padding(16)
                    .background(Color.black.opacity(0.75))
                    .cornerRadius(12)
            }
        }
        .fullScreenCover(item: $browser.activeStream) { request in
            ZStack(alignment: .topLeading) {
                NativePlayerView(request: request) {
                    browser.activeStream = nil
                }
                .ignoresSafeArea()

                Button {
                    browser.activeStream = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(.white, .black.opacity(0.55))
                }
                .padding(.top, 12)
                .padding(.leading, 16)
            }
            .background(Color.black.ignoresSafeArea())
        }
        .preferredColorScheme(.dark)
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button(action: browser.goBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 28, height: 28)
            }
            .disabled(!browser.canGoBack)
            .opacity(browser.canGoBack ? 1.0 : 0.35)

            Button(action: browser.goHome) {
                Image(systemName: "house")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 28, height: 28)
            }

            Text("NetMirror")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(Color(red: 229/255, green: 9/255, blue: 20/255))
                .lineLimit(1)

            Spacer(minLength: 8)

            Button {
                browser.useNativePlayer.toggle()
                browser.syncNativePlayerToggle()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: browser.useNativePlayer ? "play.tv.fill" : "globe")
                        .font(.system(size: 12))
                    Text(browser.useNativePlayer ? "Native" : "Web")
                        .font(.system(size: 12, weight: .semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(browser.useNativePlayer ? Color(red: 229/255, green: 9/255, blue: 20/255).opacity(0.9) : Color.white.opacity(0.14))
                .foregroundColor(.white)
                .cornerRadius(999)
            }

            Button(action: browser.reload) {
                Image(systemName: browser.isLoading ? "hourglass" : "arrow.clockwise")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 28, height: 28)
            }
        }
        .foregroundColor(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
    }
}
