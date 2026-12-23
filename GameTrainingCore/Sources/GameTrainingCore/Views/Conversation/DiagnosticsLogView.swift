import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Visor del registro de diagnóstico de Arriane: muestra en tiempo real lo que ocurre en la
/// sesión de voz (conexión, setup, audio, transcripciones crudas, interrupciones, debrief)
/// y permite copiar, compartir o limpiar el registro sin depender de la consola de Xcode.
public struct DiagnosticsLogView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var logText: String = ""
    @State private var copied = false

    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack {
                StudioUI.sheetBackground.ignoresSafeArea()
                VStack(spacing: 0) {
                    infoBanner
                        .padding(.horizontal, 14)
                        .padding(.top, 8)
                        .padding(.bottom, 6)

                    if logText.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundColor(StudioUI.mutedWhite)
                            Text("Todavía no hay registros")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(StudioUI.primaryWhite)
                            Text("Inicia una conversación con un avatar y vuelve aquí para ver el detalle de conexión, audio y transcripciones.")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(StudioUI.secondaryWhite)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 28)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollViewReader { proxy in
                            ScrollView {
                                Text(logText)
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundColor(StudioUI.primaryWhite)
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(12)
                                    .id("log-bottom")
                            }
                            .background(Color.black.opacity(0.35))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(StudioUI.subtleBorder, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .padding(.horizontal, 14)
                            .padding(.bottom, 8)
                            .onAppear { proxy.scrollTo("log-bottom", anchor: .bottom) }
                            .onChange(of: logText) { _ in
                                withAnimation(.easeOut(duration: 0.15)) {
                                    proxy.scrollTo("log-bottom", anchor: .bottom)
                                }
                            }
                        }
                    }

                    actionBar
                        .padding(.horizontal, 14)
                        .padding(.bottom, 12)
                }
            }
            .navigationTitle("Registro de diagnóstico")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                        .foregroundColor(StudioUI.arrianeRose)
                }
            }
            .toolbarBackground(StudioUI.sheetBackground, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
        .task { await refreshLoop() }
    }

    private var infoBanner: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(StudioUI.arrianeRose)
                Text("Se actualiza automáticamente · también visible en Xcode y Consola.app")
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundColor(StudioUI.secondaryWhite)
            }
            Text(GameLogger.logFilePath)
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                .foregroundColor(StudioUI.mutedWhite)
                .lineLimit(2)
                .truncationMode(.middle)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(StudioUI.cardSurface))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(StudioUI.subtleBorder, lineWidth: 1))
    }

    private var actionBar: some View {
        HStack(spacing: 10) {
            Button(action: copyLog) {
                HStack(spacing: 6) {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text(copied ? "Copiado" : "Copiar")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                }
                .foregroundColor(StudioUI.primaryWhite)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(Capsule().fill(StudioUI.controlBlackContainer))
                .overlay(Capsule().stroke(StudioUI.buttonBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(logText.isEmpty)

            ShareLink(item: logText.isEmpty ? "Sin registros" : logText) {
                HStack(spacing: 6) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 12, weight: .bold))
                    Text("Compartir")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(Capsule().fill(StudioUI.arrianeRose))
            }
            .buttonStyle(.plain)
            .disabled(logText.isEmpty)

            Button(role: .destructive, action: clearLog) {
                Image(systemName: "trash.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(StudioUI.arrianeSoftRed)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(StudioUI.controlBlackContainer))
                    .overlay(Circle().stroke(StudioUI.subtleBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Limpiar registro")
        }
    }

    @MainActor
    private func refreshLoop() async {
        logText = GameLogger.recentLogText(limit: 900)
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { break }
            let updated = GameLogger.recentLogText(limit: 900)
            if updated != logText {
                logText = updated
            }
        }
    }

    private func copyLog() {
        #if canImport(UIKit)
        UIPasteboard.general.string = logText
        #endif
        copied = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            copied = false
        }
    }

    private func clearLog() {
        GameLogger.clearLogs()
        GameLogger.conversation("🧹 Registro de diagnóstico limpiado por el usuario.")
        logText = GameLogger.recentLogText(limit: 900)
    }
}
