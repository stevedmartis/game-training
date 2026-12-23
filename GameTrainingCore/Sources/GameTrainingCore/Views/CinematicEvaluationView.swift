import SwiftUI

/// Vista de Evaluación Cinematográfica Completa de Ronda
/// Presenta la experiencia visual y analítica idéntica a la finalización de un ejercicio:
/// 1. Anillo circular de nota sobre 10 con gradiente.
/// 2. Badge de evaluación AI / Local.
/// 3. Desglose interactivo de las 5 asociaciones (tocar para ver análisis cognitivo).
/// 4. Feedback sintético generado por IA.
/// 5. Recomendaciones de alto puntaje (+4 / +5 pts) interactivas.
/// 6. Botón de acción para volver o reentrenar la fase.
public struct CinematicEvaluationView: View {
    public let result: RoundResult
    public var onDismiss: () -> Void
    public var onTrainConcept: ((String) -> Void)? = nil
    
    @State private var selectedAlternativeExplanation: AlternativeExplanation? = nil
    @State private var conceptDefinitionSheet: ConceptDefinitionSheetItem? = nil
    
    public init(
        result: RoundResult,
        onDismiss: @escaping () -> Void,
        onTrainConcept: ((String) -> Void)? = nil
    ) {
        self.result = result
        self.onDismiss = onDismiss
        self.onTrainConcept = onTrainConcept
    }
    
    public var body: some View {
        ZStack {
            StudioUI.sheetBackground
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // MARK: - Barra Superior de Navegación
                topNavigationBar
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                
                // MARK: - Contenido de la Evaluación (Fijo y Estático, sin arrastre lateral)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 16) {
                        mainEvaluationCard
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 8)
                }
                .scrollBounceBehavior(.basedOnSize, axes: .vertical)
                .frame(maxWidth: .infinity)
                
                // MARK: - Botón Fijo Inferior de Acción
                bottomActionBar
            }
        }
        .sheet(item: $selectedAlternativeExplanation) { explanation in
            explanationSheet(for: explanation)
        }
        .sheet(item: $conceptDefinitionSheet) { item in
            ConceptDefinitionDialogView(concept: item.concept) {
                conceptDefinitionSheet = nil
            }
        }
    }
    
    // MARK: - Barra Superior
    private var topNavigationBar: some View {
        HStack {
            Button(action: {
                onDismiss()
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .bold))
                    Text("Volver")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundColor(StudioUI.accentCyan)
            }
            
            Spacer()
            
            HStack(spacing: 6) {
                Circle()
                    .fill(result.isEvaluatedByAI ? StudioUI.accentCyan : StudioUI.amberGold)
                    .frame(width: 7, height: 7)
                Text("EVALUACIÓN DE FASE")
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundColor(StudioUI.primaryWhite)
            }
            
            Spacer()
            
            Button("Cerrar") {
                onDismiss()
            }
            .font(.system(size: 13, weight: .bold))
            .foregroundColor(StudioUI.mutedWhite)
        }
    }
    
    // MARK: - Tarjeta Principal de Evaluación Cinematográfica
    private var mainEvaluationCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Cabecera con concepto y Circular Progress de Nota
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Button(action: {
                        #if os(iOS)
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        #endif
                        conceptDefinitionSheet = ConceptDefinitionSheetItem(concept: result.concept)
                    }) {
                        HStack(spacing: 6) {
                            Text(result.concept.uppercased())
                                .font(.system(size: 28, weight: .black, design: .rounded))
                                .foregroundColor(StudioUI.primaryWhite)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            
                            Image(systemName: "info.circle")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(StudioUI.accentCyan.opacity(0.8))
                        }
                    }
                    .buttonStyle(.plain)
                    
                    HStack(spacing: 8) {
                        Text("\(result.totalScore)/30 PTS")
                            .font(.system(size: 14, weight: .black, design: .monospaced))
                            .foregroundColor(result.totalScore >= 18 ? StudioUI.amberGold : StudioUI.primaryWhite)
                        
                        Text("+\(result.xpEarned) XP")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.amberGold)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(StudioUI.amberGold.opacity(0.18))
                            .clipShape(Capsule())
                    }
                }
                
                Spacer()
                
                // Circular Progress Ring para la Nota sobre 10 (gradiente azul de marca)
                let passingGrade = result.gradeOutOf10 >= 4.0
                let ringTextColor = passingGrade ? StudioUI.brandBlueLight : StudioUI.recordRed
                ZStack {
                    Circle()
                        .fill((passingGrade ? StudioUI.brandBlue : StudioUI.recordRed).opacity(0.12))
                        .frame(width: 68, height: 68)
                    Circle()
                        .stroke(StudioUI.controlBlackContainer, lineWidth: 6)
                        .frame(width: 68, height: 68)
                    
                    Circle()
                        .trim(from: 0.0, to: CGFloat(min(result.gradeOutOf10 / 10.0, 1.0)))
                        .stroke(
                            LinearGradient(
                                colors: passingGrade
                                    ? [StudioUI.brandBlueLight, StudioUI.brandBlue, StudioUI.brandBlueDeep]
                                    : [StudioUI.recordRed, StudioUI.recordRed.opacity(0.8)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            style: StrokeStyle(lineWidth: 6, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 68, height: 68)
                        .shadow(color: (passingGrade ? StudioUI.brandBlue : StudioUI.recordRed).opacity(0.45), radius: 7, x: 0, y: 0)
                    
                    VStack(spacing: 0) {
                        Text(String(format: "%.1f", result.gradeOutOf10))
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .foregroundColor(ringTextColor)
                        Text("/ 10")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(StudioUI.mutedWhite)
                    }
                }
            }
            
            Divider()
                .background(StudioUI.subtleBorder)
            
            // Lista de las 5 palabras evaluadas (Interactiva)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("TUS ASOCIACIONES")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(StudioUI.mutedWhite)
                    Spacer()
                    Text("Toca para ver desglose 💡")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(StudioUI.accentCyan)
                }
                .padding(.horizontal, 2)
                
                ForEach(result.associations) { item in
                    Button(action: {
                        selectedAlternativeExplanation = LateralGameEngine.shared.getExplanationForEvaluatedAssociation(
                            item: item,
                            concept: result.concept,
                            fallbackAlternatives: result.strongAlternatives
                        )
                    }) {
                        HStack {
                            Text(item.word)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(StudioUI.primaryWhite)
                            
                            Spacer()
                            
                            Text(item.scoreDescription)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(StudioUI.mutedWhite)
                            
                            Text("\(item.score) pts")
                                .font(.system(size: 10, weight: .black))
                                .foregroundColor(badgeTextColor(for: item.score))
                                .frame(width: 44, height: 22)
                                .background(badgeFillStyle(for: item.score))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(
                                            item.score == 5 ? Color.white.opacity(0.55) : badgeColor(for: item.score).opacity(item.score == 4 ? 0.7 : 0.4),
                                            lineWidth: item.score >= 4 ? 1.0 : 0.8
                                        )
                                )
                                .shadow(color: item.score == 5 ? StudioUI.amberGold.opacity(0.45) : .clear, radius: 4, x: 0, y: 1)
                            
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(StudioUI.mutedWhite.opacity(0.4))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.35))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(StudioUI.subtleBorder.opacity(0.4), lineWidth: 0.6)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            
            // Resumen de Feedback de la IA
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "sparkle")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(StudioUI.accentCyan)
                    .padding(.top, 2)
                Text(result.feedbackSummary)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(StudioUI.secondaryWhite)
                    .lineSpacing(3)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(StudioUI.controlBlackContainer)
            .cornerRadius(8)
            
            // Recomendaciones Específicas de Alto Puntaje (+4 / +5 pts)
            if !result.strongAlternatives.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(StudioUI.amberGold)
                        Text("RECOMENDACIONES DE ALTO PUNTAJE (+4 / +5 PTS):")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundColor(StudioUI.amberGold)
                        
                        Spacer()
                        
                        Text("Toca para ver análisis 💡")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(StudioUI.accentCyan)
                    }
                    .padding(.horizontal, 16)
                    
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(result.strongAlternatives, id: \.self) { alt in
                                Button(action: {
                                    selectedAlternativeExplanation = result.explanation(for: alt) ?? LateralGameEngine.shared.getExplanation(for: alt, concept: result.concept)
                                }) {
                                    Text(alt)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(StudioUI.primaryWhite)
                                        .lineLimit(1)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(StudioUI.controlBlackContainer)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke(StudioUI.accentCyan.opacity(0.7), lineWidth: 1.0)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 4)
                    }
                }
                .padding(.vertical, 10)
                .padding(.horizontal, -16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.black.opacity(0.35))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(StudioUI.elevatedBlackContainer)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(StudioUI.subtleBorder, lineWidth: 1.0)
        )
    }
    
    // MARK: - Botón Fijo Inferior de Acción
    private var bottomActionBar: some View {
        HStack(spacing: 12) {
            if let onTrainConcept = onTrainConcept {
                Button(action: {
                    onTrainConcept(result.concept)
                }) {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.counterclockwise.circle.fill")
                            .font(.system(size: 18, weight: .black))
                            .foregroundColor(.black)
                        
                        VStack(alignment: .leading, spacing: 1) {
                            Text("REINTENTAR FASE")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .foregroundColor(.black.opacity(0.75))
                            Text("ENTRENAR '\(result.concept.uppercased())'")
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .foregroundColor(.black)
                                .lineLimit(1)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "play.fill")
                            .font(.system(size: 13, weight: .black))
                            .foregroundColor(.black.opacity(0.85))
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    .background(StudioUI.primaryButtonBackground)
                    .clipShape(Capsule())
                    .shadow(color: Color.white.opacity(0.16), radius: 10, x: 0, y: 4)
                }
                .buttonStyle(.plain)
            } else {
                Button(action: {
                    onDismiss()
                }) {
                    HStack {
                        Spacer()
                        Text("VOLVER AL ROADMAP")
                            .font(.system(size: 14, weight: .black, design: .monospaced))
                            .foregroundColor(.black)
                        Spacer()
                    }
                    .padding(.vertical, 14)
                    .background(StudioUI.accentCyan)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 14)
    }
    
    // MARK: - Dialog Explicativo de Recomendaciones de Alto Puntaje
    private func explanationSheet(for item: AlternativeExplanation) -> some View {
        ZStack {
            StudioUI.sheetBackground
                .ignoresSafeArea()
            
            VStack(alignment: .leading, spacing: 14) {
                // Indicador de arrastre superior
                HStack {
                    Spacer()
                    Capsule()
                        .fill(StudioUI.subtleBorder)
                        .frame(width: 38, height: 4)
                    Spacer()
                }
                .padding(.top, 8)
                
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        // Cabecera con concepto y término
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(StudioUI.accentCyan)
                                        .frame(width: 6, height: 6)
                                    Text("ANÁLISIS LATERAL")
                                        .font(.system(size: 10, weight: .black, design: .monospaced))
                                        .foregroundColor(StudioUI.accentCyan)
                                    Text("· CONCEPTO: \(item.concept.uppercased())")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(StudioUI.mutedWhite)
                                }
                                
                                Text("\"\(item.word.uppercased())\"")
                                    .font(.system(size: 26, weight: .black, design: .rounded))
                                    .foregroundColor(StudioUI.primaryWhite)
                            }
                            
                            Spacer()
                            
                            // Chip de puntaje
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("+\(item.score) PTS")
                                    .font(.system(size: 15, weight: .black, design: .monospaced))
                                    .foregroundColor(badgeTextColor(for: item.score))
                                Text(item.category)
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(item.score == 5 ? Color.black.opacity(0.75) : StudioUI.mutedWhite)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(badgeFillStyle(for: item.score))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(
                                        item.score == 5 ? Color.white.opacity(0.55) : badgeColor(for: item.score).opacity(item.score == 4 ? 0.7 : 0.4),
                                        lineWidth: item.score >= 4 ? 1.0 : 0.8
                                    )
                            )
                            .shadow(color: item.score == 5 ? StudioUI.amberGold.opacity(0.45) : .clear, radius: 6, x: 0, y: 2)
                        }
                        
                        Divider()
                            .background(StudioUI.subtleBorder)
                        
                        // 1. Significado Breve de la Palabra
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Image(systemName: "book.closed.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(StudioUI.amberGold)
                                Text("SIGNIFICADO DE LA PALABRA:")
                                    .font(.system(size: 10, weight: .black, design: .monospaced))
                                    .foregroundColor(StudioUI.primaryWhite)
                            }
                            
                            Text(item.effectiveDefinition)
                                .font(.system(size: 13, weight: .regular))
                                .foregroundColor(StudioUI.primaryWhite.opacity(0.95))
                                .lineSpacing(3)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(StudioUI.controlBlackContainer)
                                .cornerRadius(10)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(StudioUI.subtleBorder, lineWidth: 0.8)
                                )
                        }
                        
                        // 2. Por qué tiene este puntaje / calificación
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Image(systemName: "brain.head.profile")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(StudioUI.accentCyan)
                                Text(item.score >= 4 ? "¿POR QUÉ TIENE ALTO PUNTAJE PARA '\(item.concept.uppercased())'?" : "¿POR QUÉ TIENE ESTA CALIFICACIÓN PARA '\(item.concept.uppercased())'?")
                                    .font(.system(size: 10, weight: .black, design: .monospaced))
                                    .foregroundColor(StudioUI.primaryWhite)
                            }
                            
                            Text(item.explanation)
                                .font(.system(size: 13, weight: .regular))
                                .foregroundColor(StudioUI.secondaryWhite)
                                .lineSpacing(4)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(StudioUI.controlBlackContainer)
                                .cornerRadius(10)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(StudioUI.subtleBorder, lineWidth: 0.8)
                                )
                        }
                        
                        // 3. Aplicación Práctica / Ejemplo o Consejo Cognitivo con palabra recomendada textual
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Image(systemName: "quote.bubble.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(StudioUI.amberGold)
                                Text(item.score >= 4 ? "APLICACIÓN EN CONVERSACIÓN REAL:" : "CONSEJO COGNITIVO & PALABRA RECOMENDADA (+4 / +5 PTS):")
                                    .font(.system(size: 10, weight: .black, design: .monospaced))
                                    .foregroundColor(StudioUI.primaryWhite)
                            }
                            
                            VStack(alignment: .leading, spacing: 10) {
                                if item.score < 4, let suggested = item.suggestedAlternative, !suggested.isEmpty {
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack(spacing: 8) {
                                            Image(systemName: "sparkles")
                                                .font(.system(size: 11, weight: .black))
                                                .foregroundColor(StudioUI.amberGold)
                                            Text("MEJOR OPCIÓN (+4 / +5 PTS):")
                                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                                .foregroundColor(StudioUI.amberGold)
                                            Text("\"\(suggested.uppercased())\"")
                                                .font(.system(size: 12, weight: .black, design: .rounded))
                                                .foregroundColor(.black)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(StudioUI.amberGold)
                                                .clipShape(Capsule())
                                        }
                                        
                                        if let altExp = item.suggestedAlternativeExplanation, !altExp.isEmpty {
                                            Text(altExp)
                                                .font(.system(size: 12, weight: .regular))
                                                .foregroundColor(StudioUI.secondaryWhite)
                                                .lineSpacing(3)
                                        }
                                    }
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(StudioUI.amberGold.opacity(0.10))
                                    .cornerRadius(8)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(StudioUI.amberGold.opacity(0.4), lineWidth: 0.9)
                                    )
                                }
                                
                                Text(item.usageExample)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(StudioUI.primaryWhite)
                                    .lineSpacing(4)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.black.opacity(0.6))
                            .cornerRadius(10)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(StudioUI.selectedBorder, lineWidth: 0.8)
                            )
                        }
                        
                        // 3. Test de Congruencia (Shit Test) para respuestas y recomendaciones de alto puntaje
                        if let shitTest = item.effectiveShitTest {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 6) {
                                    Image(systemName: "flame.fill")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(StudioUI.accentCyan)
                                    Text("TEST DE CONGRUENCIA (SHIT TEST):")
                                        .font(.system(size: 10, weight: .black, design: .monospaced))
                                        .foregroundColor(StudioUI.primaryWhite)
                                    Spacer()
                                    Text("DINÁMICA SOCIAL")
                                        .font(.system(size: 8, weight: .black, design: .monospaced))
                                        .foregroundColor(StudioUI.accentCyan)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(StudioUI.accentCyan.opacity(0.15))
                                        .clipShape(Capsule())
                                }
                                
                                VStack(alignment: .leading, spacing: 10) {
                                    // Desafío de Ella (debe contener el concepto)
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 5) {
                                            Circle()
                                                .fill(StudioUI.amberGold)
                                                .frame(width: 5, height: 5)
                                            Text("ELLA (TEST CON '\(item.concept.uppercased())'):")
                                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                                .foregroundColor(StudioUI.amberGold)
                                        }
                                        Text("“\(shitTest.question)”")
                                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                                            .foregroundColor(StudioUI.primaryWhite.opacity(0.95))
                                            .italic()
                                            .lineSpacing(3)
                                    }
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(StudioUI.amberGold.opacity(0.08))
                                    .cornerRadius(8)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(StudioUI.amberGold.opacity(0.3), lineWidth: 0.8)
                                    )
                                    
                                    // Tu Respuesta Alfa (debe contener la palabra clave de respuesta)
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 5) {
                                            Circle()
                                                .fill(StudioUI.accentCyan)
                                                .frame(width: 5, height: 5)
                                            Text("TU RESPUESTA ALFA (CON '\(item.word.uppercased())'):")
                                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                                .foregroundColor(StudioUI.accentCyan)
                                        }
                                        Text("“\(shitTest.response)”")
                                            .font(.system(size: 12, weight: .bold, design: .rounded))
                                            .foregroundColor(StudioUI.primaryWhite)
                                            .lineSpacing(3)
                                    }
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(StudioUI.accentCyan.opacity(0.08))
                                    .cornerRadius(8)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(StudioUI.accentCyan.opacity(0.35), lineWidth: 0.8)
                                    )
                                }
                                .padding(12)
                                .background(StudioUI.controlBlackContainer)
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(StudioUI.subtleBorder, lineWidth: 0.8)
                                )
                            }
                        }
                    }
                    .padding(.bottom, 8)
                }
                .scrollBounceBehavior(.basedOnSize)
                
                // Botón Entendido
                Button(action: {
                    selectedAlternativeExplanation = nil
                }) {
                    Text("ENTENDIDO")
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(StudioUI.accentCyan)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(20)
        }
    }
    
    private func gradePerformanceColor(for grade: Double) -> Color {
        if grade >= 7.0 {
            return StudioUI.accentCyan
        } else if grade >= 5.0 {
            return StudioUI.secondaryWhite
        } else if grade >= 4.0 {
            return StudioUI.mutedWhite
        } else {
            return StudioUI.recordRed
        }
    }
    
    private func badgeColor(for score: Int) -> Color {
        switch score {
        case 5: return StudioUI.amberGold
        case 4: return StudioUI.successGreen
        case 3: return StudioUI.brandBlueLight
        case 2: return StudioUI.secondaryWhite
        default: return StudioUI.mutedWhite
        }
    }
    
    /// Texto del chip de puntuación: el 5 va en negro sobre dorado para destacar al máximo.
    private func badgeTextColor(for score: Int) -> Color {
        score == 5 ? .black : badgeColor(for: score)
    }
    
    /// Fondo del chip de puntuación: 5 con gradiente dorado llamativo, 4 con tinte verde y el resto neutro.
    private func badgeFillStyle(for score: Int) -> AnyShapeStyle {
        if score == 5 {
            return AnyShapeStyle(LinearGradient(
                colors: [
                    StudioUI.amberGold,
                    Color(red: 1.0, green: 0.58, blue: 0.16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ))
        } else if score == 4 {
            return AnyShapeStyle(StudioUI.successGreen.opacity(0.20))
        }
        return AnyShapeStyle(StudioUI.controlBlackContainer)
    }
}
