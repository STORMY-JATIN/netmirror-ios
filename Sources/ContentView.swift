import SwiftUI

struct ContentView: View {
    @StateObject private var browser = WebBrowserState()

    var body: some View {
        VStack(spacing: 0) {
            topBar

            ZStack {
                WebViewContainer(state: browser)
                    .ignoresSafeArea(edges: .bottom)

                if browser.isLoading && !browser.adBlockReady {
                    ProgressView("Loading rules…")
                        .tint(Color(red: 229/255, green: 9/255, blue: 20/255))
                        .foregroundColor(.white)
                        .padding(16)
                        .background(Color.black.opacity(0.75))
                        .cornerRadius(12)
                }
            }
        }
        .background(Color(red: 20/255, green: 20/255, blue: 20/255).ignoresSafeArea())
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
                        .padding(.top, 14)
                        .padding(.leading, 16)
                }
            }
            .background(Color.black.ignoresSafeArea())
        }
        .preferredColorScheme(.dark)
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            Button(action: browser.goBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
            }
            .disabled(!browser.canGoBack)
            .opacity(browser.canGoBack ? 1.0 : 0.35)

            Button(action: browser.goHome) {
                Image(systemName: "house")
                    .font(.system(size: 15, weight: .semibold))
            }

            Text("NetMirror")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(Color(red: 229/255, green: 9/255, blue: 20/255))

            Spacer()

            Button {
                browser.useNativePlayer.toggle()
                browser.syncNativePlayerToggle()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: browser.useNativePlayer ? "play.tv.fill" : "globe")
                        .font(.system(size: 12))
                    Text(browser.useNativePlayer ? "Native" : "Web")
                        .font(.system(size: 12, weight: .semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(browser.useNativePlayer ? Color(red: 229/255, green: 9/255, blue: 20/255).opacity(0.9) : Color.white.opacity(0.14))
                .foregroundColor(.white)
                .cornerRadius(999)
            }

            Button(action: browser.reload) {
                Image(systemName: browser.isLoading ? "hourglass" : "arrow.clockwise")
                    .font(.system(size: 15, weight: .semibold))
            }
        }
        .foregroundColor(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(red: 20/255, green: 20/255, blue: 20/255))
    }
}
