import SwiftUI
import UIKit

struct QuickMenuSheet: View {
    @ObservedObject var model: WebViewModel
    @ObservedObject var lockManager: BiometricAuthManager

    @Binding var biometricLockEnabled: Bool
    @Binding var privacyBlurEnabled: Bool
    @Binding var hideStatusBar: Bool
    @Binding var adBlockEnabled: Bool

    @Environment(\.dismiss) private var dismiss

    @State private var showResetAlert = false
    @State private var statusBanner: String?

    private let brandPink = Color(red: 235.0 / 255.0, green: 23.0 / 255.0, blue: 111.0 / 255.0)

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        quickNavButton(icon: "chevron.backward", label: "Atrás", disabled: !model.canGoBack) {
                            model.goBack()
                            dismiss()
                        }
                        quickNavButton(icon: "chevron.forward", label: "Adelante", disabled: !model.canGoForward) {
                            model.goForward()
                            dismiss()
                        }
                        quickNavButton(icon: "arrow.clockwise", label: "Recargar") {
                            model.reload()
                            dismiss()
                        }
                        quickNavButton(icon: "arrow.up.to.line", label: "Arriba") {
                            model.scrollToTop()
                            dismiss()
                        }
                        quickNavButton(icon: "house.fill", label: "Inicio") {
                            model.goHome()
                            dismiss()
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Navegación rápida")
                }

                Section("Accesos directos") {
                    shortcutRow(icon: "iphone", title: "Portada móvil", path: "/movil/")
                    shortcutRow(icon: "globe", title: "Portada principal", path: "/")
                }

                Section("Enlace actual") {
                    if let url = model.currentURL {
                        Text(url.absoluteString)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)

                        ShareLink(item: url) {
                            Label("Compartir enlace", systemImage: "square.and.arrow.up")
                        }

                        Button {
                            UIPasteboard.general.url = url
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            statusBanner = "Enlace copiado al portapapeles."
                        } label: {
                            Label("Copiar enlace", systemImage: "doc.on.doc")
                        }

                        Button {
                            UIApplication.shared.open(url)
                            dismiss()
                        } label: {
                            Label("Abrir en Safari", systemImage: "safari")
                        }
                    }
                }

                Section("Privacidad y pantalla") {
                    Toggle(isOn: $adBlockEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("Bloquear publicidad y popups", systemImage: "shield.lefthalf.filled")
                            if model.blockedAdsCount > 0 {
                                Text("\(model.blockedAdsCount) elementos bloqueados en esta sesión")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Toggle(isOn: Binding(
                        get: { biometricLockEnabled },
                        set: { newValue in
                            if newValue {
                                lockManager.authenticate(reason: "Activar bloqueo con \(lockManager.biometryLabel)") { ok in
                                    if ok {
                                        biometricLockEnabled = true
                                    }
                                }
                            } else {
                                lockManager.authenticate(reason: "Desactivar bloqueo con \(lockManager.biometryLabel)") { ok in
                                    if ok {
                                        biometricLockEnabled = false
                                    }
                                }
                            }
                        }
                    )) {
                        Label("Bloquear con \(lockManager.biometryLabel)", systemImage: lockManager.biometryIconName)
                    }

                    Toggle(isOn: $privacyBlurEnabled) {
                        Label("Ocultar vista previa en multitarea", systemImage: "eye.slash")
                    }

                    Toggle(isOn: $hideStatusBar) {
                        Label("Ocultar barra de estado (inmersivo)", systemImage: "rectangle.inset.filled")
                    }
                }

                Section("Almacenamiento") {
                    Button {
                        model.clearCacheOnly {
                            statusBanner = "Caché limpiada (sesión conservada)."
                        }
                    } label: {
                        Label("Limpiar caché web", systemImage: "sparkles")
                    }

                    Button(role: .destructive) {
                        showResetAlert = true
                    } label: {
                        Label("Borrar cookies y datos", systemImage: "trash")
                    }
                }
            }
            .navigationTitle("HispaSexy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Listo") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .overlay(alignment: .bottom) {
                if let statusBanner {
                    Text(statusBanner)
                        .font(.footnote.weight(.medium))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(.bottom, 12)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .onAppear {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                                withAnimation {
                                    self.statusBanner = nil
                                }
                            }
                        }
                }
            }
            .alert("¿Borrar cookies y datos?", isPresented: $showResetAlert) {
                Button("Cancelar", role: .cancel) {}
                Button("Borrar todo", role: .destructive) {
                    model.clearAllWebsiteData {
                        dismiss()
                    }
                }
            } message: {
                Text("Se eliminarán las cookies, preferencias de tema y datos almacenados.")
            }
        }
        .tint(brandPink)
    }

    private func quickNavButton(
        icon: String,
        label: String,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                Text(label)
                    .font(.caption2)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.35 : 1.0)
    }

    private func shortcutRow(icon: String, title: String, path: String) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            model.navigate(toPath: path)
            dismiss()
        } label: {
            Label(title, systemImage: icon)
        }
    }
}
