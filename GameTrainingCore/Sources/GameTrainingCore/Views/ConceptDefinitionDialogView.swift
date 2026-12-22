import SwiftUI

/// Wrapper identificable para presentar el diálogo modal de definición de un concepto
public struct ConceptDefinitionSheetItem: Identifiable, Equatable {
    public let id = UUID()
    public let concept: String
    
    public init(concept: String) {
        self.concept = concept
    }
}

/// Modal dialog unificado para consultar la definición del concepto activo
/// Se utiliza tanto en la vista de escucha del ejercicio como en las vistas de evaluación.
public struct ConceptDefinitionDialogView: View {
    public let concept: String
    public let onDismiss: () -> Void
    
    @State private var result: GeminiAIService.ConceptDefinitionResult?
    @State private var isLoading: Bool = false
    
    public init(concept: String, onDismiss: @escaping () -> Void) {
        self.concept = concept
        self.onDismiss = onDismiss
        
        // Precarga instantánea si existe en caché o diccionario local (cero parpadeo)
        if let cached = GeminiAIService.shared.cachedConceptDefinition(for: concept) {
            _result = State(initialValue: cached)
            _isLoading = State(initialValue: false)
        } else if let exact = LateralGameEngine.shared.getExactDictionaryDefinition(for: concept) {
            _result = State(initialValue: GeminiAIService.ConceptDefinitionResult(definition: exact, figurativeNuance: nil))
            _isLoading = State(initialValue: false)
        } else {
            _result = State(initialValue: nil)
            _isLoading = State(initialValue: true)
        }
    }
    
    public var body: some View {
        ZStack {
            StudioUI.sheetBackground
                .ignoresSafeArea()
            
            VStack(alignment: .leading, spacing: 14) {
                // Indicador superior de arrastre
                HStack {
                    Spacer()
                    Capsule()
                        .fill(StudioUI.subtleBorder)
                        .frame(width: 38, height: 4)
                    Spacer()
                }
                .padding(.top, 8)
                
                // Cabecera del concepto
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: "book.closed.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(StudioUI.amberGold)
                            Text("DEFINICIÓN DEL CONCEPTO")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundColor(StudioUI.amberGold)
                                .tracking(1.0)
                        }
                        
                        Text(concept.uppercased())
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundColor(StudioUI.primaryWhite)
                            .tracking(1.0)
                    }
                    
                    Spacer()
                    
                    Button(action: onDismiss) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(StudioUI.mutedWhite.opacity(0.75))
                    }
                    .buttonStyle(.plain)
                }
                
                Divider()
                    .background(StudioUI.subtleBorder)
                
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        if isLoading && result == nil {
                            HStack(spacing: 10) {
                                ProgressView()
                                    .tint(StudioUI.accentCyan)
                                Text("Consultando definición...")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(StudioUI.mutedWhite)
                            }
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 28)
                        } else if let res = result {
                            // Significado Principal
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(StudioUI.accentCyan)
                                        .frame(width: 6, height: 6)
                                    Text("SIGNIFICADO:")
                                        .font(.system(size: 10, weight: .black, design: .monospaced))
                                        .foregroundColor(StudioUI.accentCyan)
                                }
                                
                                Text(res.definition)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(StudioUI.primaryWhite)
                                    .lineSpacing(4)
                                    .padding(14)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(StudioUI.controlBlackContainer)
                                    .cornerRadius(12)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(StudioUI.subtleBorder, lineWidth: 0.9)
                                    )
                            }
                            
                            // Acepción figurada / uso cotidiano (si existe)
                            if let nuance = res.figurativeNuance?.trimmingCharacters(in: .whitespacesAndNewlines),
                               !nuance.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "sparkles")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(StudioUI.amberGold)
                                        Text("MATIZ / USO FIGURADO:")
                                            .font(.system(size: 10, weight: .black, design: .monospaced))
                                            .foregroundColor(StudioUI.amberGold)
                                    }
                                    
                                    Text(nuance)
                                        .font(.system(size: 13, weight: .regular))
                                        .foregroundColor(StudioUI.secondaryWhite)
                                        .lineSpacing(4)
                                        .padding(12)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(StudioUI.amberGold.opacity(0.08))
                                        .cornerRadius(12)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .stroke(StudioUI.amberGold.opacity(0.3), lineWidth: 0.8)
                                        )
                                }
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollBounceBehavior(.basedOnSize)
                
                Button(action: onDismiss) {
                    Text("ENTENDIDO")
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(StudioUI.accentCyan)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.bottom, 6)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .presentationDetents([.height(330), .medium])
        .presentationDragIndicator(.hidden)
        .task {
            if result == nil {
                isLoading = true
                let fetched = await GeminiAIService.shared.fetchConceptDefinition(concept: concept)
                await MainActor.run {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        self.result = fetched
                        self.isLoading = false
                    }
                }
            }
        }
    }
}
