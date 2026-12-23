import Foundation

/// Genera un informe en texto plano de una sesión con Arriane (metadatos, debrief completo
/// y transcripción íntegra) listo para copiar al portapapeles, compartir o analizar.
public enum ConversationSessionExporter {

    public static func plainText(
        from presentation: DebriefPresentation,
        avatarName: String? = nil,
        locale: Locale = Locale(identifier: "es_ES"),
        timeZone: TimeZone = .current
    ) -> String {
        let debrief = presentation.debrief
        let snapshots = [presentation.avatarSnapshot].compactMap { $0 }
        let resolvedAvatar = AvatarDirectory.profile(id: presentation.avatarID, snapshots: snapshots) ?? AvatarCatalog.defaultAvatar
        let resolvedAvatarName = avatarName ?? resolvedAvatar.name
        let turnEvaluations = debrief.turnEvaluations.isEmpty
            ? LocalConversationDebriefer.turnEvaluations(
                from: presentation.transcript,
                avatarName: resolvedAvatarName,
                avatar: resolvedAvatar
            )
            : debrief.turnEvaluations
        var lines: [String] = []

        let dateFormatter = DateFormatter()
        dateFormatter.locale = locale
        dateFormatter.timeZone = timeZone
        dateFormatter.dateFormat = "d MMM yyyy, HH:mm"

        let timeFormatter = DateFormatter()
        timeFormatter.locale = locale
        timeFormatter.timeZone = timeZone
        timeFormatter.dateFormat = "HH:mm:ss"

        let userTurns = presentation.transcript.filter { $0.speaker == .user }.count
        let arrianeTurns = presentation.transcript.filter { $0.speaker == .arriane }.count
        let interruptedCount = presentation.transcript.filter { $0.isInterrupted }.count

        lines.append("INFORME DE SESIÓN CON \(resolvedAvatarName.uppercased())")
        lines.append(String(repeating: "=", count: 38))
        lines.append("Avatar: \(resolvedAvatarName)")
        lines.append("Fecha: \(dateFormatter.string(from: presentation.date))")
        lines.append("Modo: \(presentation.mode.title) · Dificultad: Nivel \(presentation.difficulty.rawValue) (\(presentation.difficulty.title))")
        lines.append("Duración: \(durationText(presentation.durationSeconds))")
        lines.append("Motor: \(presentation.sourceLabel)")
        lines.append("Análisis: \(debrief.generatedByAI ? "IA" : "local (heurístico)")")
        if let notice = debrief.analysisNotice, !notice.isEmpty {
            lines.append("Motivo: \(notice)")
        }
        lines.append("XP ganada: +\(presentation.xpEarned) XP")
        lines.append("Turnos: \(userTurns) tuyos · \(arrianeTurns) de \(resolvedAvatarName) · \(interruptedCount) interrumpidos")

        lines.append("")
        lines.append("RESULTADO")
        lines.append(String(repeating: "-", count: 38))
        lines.append("Nota: \(debrief.gradeText)/10 (\(debrief.scoreOutOf100)/100)")
        lines.append("Titular: \(debrief.headline)")
        lines.append("Resumen: \(debrief.summary)")

        if let outcome = debrief.storyOutcome {
            lines.append("")
            lines.append("HISTORIA CON \(resolvedAvatarName.uppercased())")
            lines.append(String(repeating: "-", count: 38))
            lines.append("- Etapa: \(outcome.stageBefore.title) → \(outcome.stageAfter.title)")
            lines.append("- Resultado: \(outcome.title)")
            lines.append("  \(outcome.message)")
            if let next = outcome.nextGoal, !next.isEmpty {
                lines.append("- Siguiente objetivo: \(next)")
            }
            if outcome.advanced, outcome.stageAfter != .encuentro {
                lines.append("- Próxima etapa: \(outcome.stageAfter.title) · \(outcome.stageAfter.goal)")
            }
        }

        if let relationship = debrief.relationship {
            lines.append("")
            lines.append("CHISPA Y CONEXIÓN")
            lines.append(String(repeating: "-", count: 38))
            lines.append("- Etapa: \(relationship.stage.title)")
            if !relationship.stage.isCompleted {
                lines.append("- Objetivo de la etapa: \(relationship.stage.goal)")
            }
            lines.append("- Chispa / marco: \(relationship.spark)/100")
            lines.append("- Conexión / comodidad: \(relationship.connection)/100")
            lines.append("- Estado: \(relationship.statusTitle)")
            lines.append("  \(relationship.statusSummary(avatarName: resolvedAvatarName))")
        }

        let openerEvaluation = debrief.openerEvaluation
            ?? LocalConversationDebriefer.openerEvaluation(from: presentation.transcript, avatar: resolvedAvatar)
        if let opener = openerEvaluation {
            lines.append("")
            lines.append("EVALUACIÓN DE APERTURA")
            lines.append(String(repeating: "-", count: 38))
            lines.append("Abridor · Veredicto: \(opener.openerVerdict.title)")
            lines.append("  Tú: \(opener.opener)")
            lines.append("  Análisis: \(opener.openerNote)")
            if let suggestion = opener.openerSuggestion, !suggestion.isEmpty {
                lines.append("  Abridor sugerido: \(suggestion)")
            }
            if let second = opener.secondOpener, !second.isEmpty,
               let secondVerdict = opener.secondOpenerVerdict {
                lines.append("Segundo abridor · Veredicto: \(secondVerdict.title)")
                lines.append("  Tú: \(second)")
                if let note = opener.secondOpenerNote, !note.isEmpty {
                    lines.append("  Análisis: \(note)")
                }
                if let suggestion = opener.secondOpenerSuggestion, !suggestion.isEmpty {
                    lines.append("  Seguimiento sugerido: \(suggestion)")
                }
            }
        }

        let openers = debrief.suggestedOpeners.isEmpty
            ? LocalConversationDebriefer.suggestedOpeners(
                for: AvatarDirectory.profile(id: presentation.avatarID, snapshots: snapshots) ?? AvatarCatalog.defaultAvatar,
                messages: presentation.transcript
            )
            : debrief.suggestedOpeners
        if !openers.isEmpty {
            lines.append("")
            lines.append("ABRIDORES SUGERIDOS")
            lines.append(String(repeating: "-", count: 38))
            for (index, opener) in openers.enumerated() {
                lines.append("\(index + 1). «\(opener)»")
            }
        }

        lines.append("")
        lines.append("COMPETENCIAS")
        lines.append(String(repeating: "-", count: 38))
        for skill in debrief.skills {
            lines.append("- \(skill.title): \(String(format: "%.1f", skill.score))/5")
            lines.append("  \(skill.note)")
        }

        lines.append("")
        lines.append("RETOS DE CONGRUENCIA (\(debrief.passedTestsCount)/\(debrief.tests.count) superados o aceptables)")
        lines.append(String(repeating: "-", count: 38))
        if debrief.tests.isEmpty {
            lines.append("Sin retos detectados en esta sesión.")
        } else {
            for (index, test) in debrief.tests.enumerated() {
                lines.append("Reto \(index + 1) · Veredicto: \(test.verdict.title)")
                lines.append("  \(resolvedAvatarName): \(test.question)")
                if let response = test.response, !response.isEmpty {
                    lines.append("  Tú: \(response)")
                } else {
                    lines.append("  Tú: (sin respuesta)")
                }
                lines.append("  Análisis: \(test.note)")
                let suggestion = (test.suggestedResponse ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let resolvedSuggestion = suggestion.isEmpty
                    ? ConversationResponseCoach.suggestion(for: test.question, userResponse: test.response, verdict: test.verdict, avatar: resolvedAvatar)
                    : suggestion
                if !resolvedSuggestion.isEmpty {
                    lines.append("  Respuesta sugerida: \(resolvedSuggestion)")
                }
                if index < debrief.tests.count - 1 {
                    lines.append("")
                }
            }
        }

        lines.append("")
        lines.append("LECTURA TURNO A TURNO (\(turnEvaluations.count) intervenciones tuyas)")
        lines.append(String(repeating: "-", count: 38))
        if turnEvaluations.isEmpty {
            lines.append("Sin intervenciones registradas para evaluar.")
        } else {
            for turn in turnEvaluations {
                lines.append("Turno \(turn.index) · \(turn.verdict.title)")
                if let prompt = turn.prompt, !prompt.isEmpty {
                    lines.append("  \(resolvedAvatarName): \(prompt)")
                }
                lines.append("  Tú: \(turn.response)")
                lines.append("  Análisis: \(turn.note)")
                if let suggested = turn.suggestedResponse, !suggested.isEmpty {
                    lines.append("  Respuesta ejemplo: \(suggested)")
                }
                if turn.id != turnEvaluations.last?.id {
                    lines.append("")
                }
            }
        }

        lines.append("")
        lines.append("LO QUE FUNCIONÓ")
        lines.append(String(repeating: "-", count: 38))
        if debrief.strengths.isEmpty {
            lines.append("Sin fortalezas destacadas.")
        } else {
            for item in debrief.strengths {
                lines.append("- \(item)")
            }
        }

        lines.append("")
        lines.append("A PULIR")
        lines.append(String(repeating: "-", count: 38))
        if debrief.improvements.isEmpty {
            lines.append("Sin mejoras destacadas.")
        } else {
            for item in debrief.improvements {
                lines.append("- \(item)")
            }
        }

        lines.append("")
        lines.append("TU PRÓXIMA MISIÓN")
        lines.append(String(repeating: "-", count: 38))
        lines.append(debrief.exercise)

        if let strongest = debrief.strongestLine, !strongest.isEmpty {
            lines.append("")
            lines.append("TU MEJOR FRASE")
            lines.append(String(repeating: "-", count: 38))
            lines.append("«\(strongest)»")
        }

        lines.append("")
        lines.append("TRANSCRIPCIÓN COMPLETA")
        lines.append(String(repeating: "-", count: 38))
        if presentation.transcript.isEmpty {
            lines.append("(Sin mensajes registrados)")
        } else {
            for message in presentation.transcript {
                let speaker: String
                switch message.speaker {
                case .user:
                    speaker = "TÚ"
                case .arriane:
                    speaker = message.isInterrupted
                        ? "\(resolvedAvatarName.uppercased()) (interrumpida)"
                        : resolvedAvatarName.uppercased()
                }
                let timestamp = timeFormatter.string(from: message.date)
                lines.append("[\(timestamp)] \(speaker): \(message.text)")
            }
        }

        return lines.joined(separator: "\n")
    }

    private static func durationText(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        if total >= 60 {
            return "\(total / 60) min \(total % 60) s"
        }
        return "\(total) s"
    }
}
