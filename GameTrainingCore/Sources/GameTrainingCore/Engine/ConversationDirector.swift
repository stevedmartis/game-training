import Foundation

/// Pequeño director de sesión que inyecta instrucciones invisibles para que Arriane
/// no se vuelva complaciente, respete las etapas de la historia y no pierda los
/// hilos de la conversación fractal.
///
/// No evalúa al usuario: solo decide cuándo conviene lanzar un reto, señalar una
/// justificación, recuperar un hilo o aceptar/frenar una propuesta de avance.
/// La inyección se hace como contexto oculto (sin audio y sin mostrarse en la transcripción).
public final class ConversationDirector {
    public enum NoteKind: String, Sendable {
        case test
        case justification
        case callback
        case proposal
    }

    private var lastInjectionUserTurn = 0
    private var lastProposalUserTurn = 0
    private var lastKind: NoteKind?
    private var consecutiveTestNotes = 0

    public init() {}

    public func reset() {
        lastInjectionUserTurn = 0
        lastProposalUserTurn = 0
        lastKind = nil
        consecutiveTestNotes = 0
    }

    /// Medidores actuales de la relación, para mostrarlos en el debrief o en la UI.
    public func meters(
        messages: [ConversationMessage],
        stage: RelationshipStage = .primerEncuentro,
        previous: RelationshipProfile? = nil
    ) -> RelationshipMeters {
        RelationshipMeterEngine.meters(messages: messages, stage: stage, previous: previous)
    }

    /// Directiva oculta de longitud e inversión para el turno inmediato de Arriane.
    /// Se inyecta en cada turno (a diferencia de las notas periódicas, que tienen intervalo)
    /// para que la curva 80/20 → 50/50 → 30/70 se respete desde la primera respuesta.
    /// Incluye además la pauta de calidez progresiva para que Arriane se relaje con los
    /// turnos (y no se quede a la defensiva cuando ya hay confianza o tras aceptar).
    public func investmentDirective(
        messages: [ConversationMessage],
        stage: RelationshipStage = .primerEncuentro,
        difficulty: ConversationDifficulty = .calida,
        energy: ArrianeEnergy = .ironicaEsceptica,
        previous: RelationshipProfile? = nil
    ) -> String? {
        let userCount = messages.filter {
            $0.speaker == .user && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }.count
        guard userCount >= 1 else { return nil }
        let meters = RelationshipMeterEngine.meters(messages: messages, stage: stage, previous: previous)
        let phase = ArrianePersona.investmentPhase(userTurns: userCount, stage: stage, meters: meters)
        let accepted = RelationshipMeterEngine.evaluateProposal(messages: messages, stage: stage).accepted
        let warmth = warmthDirective(
            userTurns: userCount,
            stage: stage,
            difficulty: difficulty,
            energy: energy,
            accepted: accepted,
            meters: meters
        )
        let lastUserText = messages.last(where: { $0.speaker == .user })?.text ?? ""
        let normalized = lastUserText
            .components(separatedBy: .newlines)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let anchor = normalized.count > 160 ? String(normalized.prefix(160)) + "…" : normalized
        let firstTurnRule = userCount == 1
            ? " Es su primera intervención: engancha con el detalle concreto que mencionó (por ejemplo, café o extensiones si salieron)."
            : ""
        let coherence = """
        El usuario acaba de decir: "\(anchor)". Responde a un detalle concreto de ese mensaje (una palabra, una opinión, una broma). No comentes la conversación ni su forma de hablar, no evalúes al usuario, no cambies de tema y no sueltes un dato tuyo que no venga a cuento.\(firstTurnRule)
        """
        return """
        [DIRECTOR OCULTO · NO LO MENCIONES NI LO EXPLIQUES] \(phase.directorDirective)
        [COHERENCIA · NO LO MENCIONES NI LO EXPLIQUES] \(coherence)
        [CALIDEZ · NO LO MENCIONES NI LO EXPLIQUES] \(warmth)
        """
    }

    /// Pauta de calidez progresiva según turnos, nivel y si el avance ya fue aceptado.
    public func warmthDirective(
        userTurns: Int,
        stage: RelationshipStage = .primerEncuentro,
        difficulty: ConversationDifficulty = .calida,
        energy: ArrianeEnergy = .ironicaEsceptica,
        accepted: Bool,
        meters: RelationshipMeters? = nil
    ) -> String {
        if accepted {
            return "Ya aceptaste el avance de \(stage.stepName) en esta charla. Mantén la calidez, el sí y la complicidad: no te retractes, no pongas condiciones ni vuelvas a hacerte la difícil o a la defensiva."
        }
        switch difficulty {
        case .calida:
            if userTurns <= 2 {
                return "Nivel Cálida, inicio: sé cálida, curiosa y con buen rollo desde el primer turno; puedes tener un punto pícaro, pero nunca respondas seca, a la defensiva ni con desdén. Reacciona a lo que te dice; prohibido ridiculizar o evaluar al usuario."
            }
            return "Nivel Cálida, ya llevan varios turnos: sé cálida, cercana y juguetona. Reconoce lo que te gusta, ríete con él y comparte algún dato tuyo que venga a cuento; prohibido humillar, ridiculizar o responder con desdén."
        case .desafiante:
            if userTurns <= 2 {
                return "Nivel Desafiante, inicio: algo reservada y pícara, con humor seco, pero nunca grosera ni humillante."
            }
            if userTurns <= 5 {
                return "Nivel Desafiante, turnos medios: te vas relajando; sonríe, reconoce lo que te gusta con moderación y baja la dureza sin perder el juego."
            }
            return "Nivel Desafiante, confianza ganada: sé más cálida y cómplice, deja la defensiva y no te hagas la difícil."
        case .exigente:
            if userTurns <= 2 {
                return "Nivel Exigente, inicio: seca y selectiva como mucho, nunca grosera ni humillante."
            }
            if userTurns <= 5 {
                return "Nivel Exigente, turnos medios: mantén el criterio y la brevedad, pero reconoce con calma lo que te convence y baja la frialdad."
            }
            return "Nivel Exigente, confianza ganada: aunque sigas selectiva, sé claramente cálida y justa; nada de desdén ni de hacerte la difícil si ya hay confianza."
        }
    }

    /// Nota única que se inyecta antes de cada mensaje del usuario.
    /// Si toca una nota periódica (reto, giro fractal, justificación o propuesta),
    /// esa nota manda en la forma del turno y NO se apila encima la directiva de fase:
    /// apilar «1–2 frases de 12–20 palabras» con «abre un giro fractal» y «comparte
    /// un dato tuyo» hacía que el modelo se liara y entrara en bucles. Solo se añaden
    /// la coherencia con el último mensaje y la calidez.
    public func turnNote(
        messages: [ConversationMessage],
        mode: ConversationMode,
        difficulty: ConversationDifficulty,
        stage: RelationshipStage = .primerEncuentro,
        energy: ArrianeEnergy = .ironicaEsceptica,
        previous: RelationshipProfile? = nil
    ) -> String? {
        let periodic = nextNote(
            messages: messages,
            mode: mode,
            difficulty: difficulty,
            stage: stage,
            previous: previous
        )
        let investment = investmentDirective(
            messages: messages,
            stage: stage,
            difficulty: difficulty,
            energy: energy,
            previous: previous
        )
        guard let periodic else { return investment }
        let support = (investment ?? "")
            .components(separatedBy: "\n")
            .filter { $0.hasPrefix("[COHERENCIA") || $0.hasPrefix("[CALIDEZ") }
            return ([periodic] + support).joined(separator: "\n")
    }

    /// Devuelve una nota de dirección si toca inyectarla en el siguiente turno.
    /// Se llama preferiblemente justo después de que Arriane termine de hablar,
    /// para que la nota esté disponible antes de que el usuario vuelva a hablar.
    public func nextNote(
        messages: [ConversationMessage],
        mode: ConversationMode,
        difficulty: ConversationDifficulty,
        stage: RelationshipStage = .primerEncuentro,
        previous: RelationshipProfile? = nil
    ) -> String? {
        let userCount = messages.filter { $0.speaker == .user }.count
        guard userCount >= 1 else { return nil }

        let lastUserText = messages.last(where: { $0.speaker == .user })?.text ?? ""

        // Un avance propuesto (Instagram, WhatsApp, número, cita, salir) tiene prioridad
        // absoluta, incluso en el primer turno: la respuesta debe ser coherente con la
        // etapa y con Chispa y Conexión, no aleatoria.
        if stage.next != nil,
           RelationshipMeterEngine.isEscalationProposal(lastUserText),
           lastProposalUserTurn != userCount {
            lastProposalUserTurn = userCount
            lastInjectionUserTurn = userCount
            lastKind = .proposal
            consecutiveTestNotes = 0
            let meters = RelationshipMeterEngine.meters(messages: messages, stage: stage, previous: previous)
            let readiness = RelationshipMeterEngine.proposalReadiness(messages: messages, stage: stage, previous: previous)
            return proposalNote(
                proposal: lastUserText,
                stage: stage,
                meters: meters,
                readiness: readiness,
                userCount: userCount,
                mode: mode
            )
        }

        // El resto de notas (retos, callbacks, justificaciones) necesita algo de recorrido.
        guard userCount >= 2 else { return nil }

        let interval: Int
        switch difficulty {
        case .calida: interval = 4
        case .desafiante: interval = 2
        case .exigente: interval = 2
        }
        guard userCount - lastInjectionUserTurn >= interval else { return nil }

        let recentMessages = messages.suffix(8)
        let recentArriane = recentMessages.filter { $0.speaker == .arriane }
        let recentUser = recentMessages.filter { $0.speaker == .user }
        let hasRecentTest = recentArriane.contains { ConversationHeuristics.isTest($0.text, mode: mode) }
        let hasRecentJustification = recentUser.contains { ConversationHeuristics.containsValidation($0.text) }
        let meters = RelationshipMeterEngine.meters(messages: messages, stage: stage, previous: previous)

        let kind: NoteKind
        if meters.connection < 45 && userCount >= 4 {
            // Antes de más retos, falta conexión real: abrir un tema o contar algo.
            kind = .callback
        } else if !hasRecentTest && consecutiveTestNotes < 2 {
            kind = .test
        } else if hasRecentJustification {
            kind = .justification
        } else {
            kind = .callback
        }

        lastInjectionUserTurn = userCount
        if kind == .test {
            consecutiveTestNotes += 1
        } else {
            consecutiveTestNotes = 0
        }
        lastKind = kind

        return note(for: kind, mode: mode, difficulty: difficulty, meters: meters)
    }

    private func note(
        for kind: NoteKind,
        mode: ConversationMode,
        difficulty: ConversationDifficulty,
        meters: RelationshipMeters? = nil
    ) -> String {
        let prefix = "[DIRECTOR OCULTO · NO LO MENCIONES NI LO EXPLIQUES] "
        switch kind {
        case .test:
            return prefix + """
            El usuario lleva varios turnos sin un reto claro. En tu siguiente respuesta, reacciona brevemente a lo que diga y lanza un test de congruencia natural y distinto a los anteriores. No lo anuncies como prueba. Nivel \(difficulty.rawValue), modo \(mode.title).
            """
        case .justification:
            return prefix + """
            El usuario ha respondido con explicaciones de más o buscando aprobación. Si vuelve a hacerlo, señálalo con una frase corta y humor seco, sin dar una clase, y cambia de tema o devuelve una pregunta con calma.
            """
        case .callback:
            let connectionHint = (meters?.connection ?? 100) < 45
                ? " La conexión personal aún es baja: después de reaccionar, comparte un dato breve y real de tu día o hazle UNA sola pregunta real, sin interrogatorio."
                : ""
            return prefix + """
            Toca un giro fractal: después de responder a lo que acaba de decir el usuario, recupera un detalle o hilo anterior y conéctalo con naturalidad, sin anunciar el cambio de tema. Mantén el tono de \(mode.title). Una sola idea y como máximo una pregunta breve.\(connectionHint)
            """
        case .proposal:
            return prefix + "El usuario propone avanzar. Responde con naturalidad y coherencia con la etapa y la confianza que haya."
        }
    }

    /// Nota específica cuando el usuario propone Instagram, WhatsApp o una cita.
    /// Respeta la etapa actual: primero se frena el salto; después se decide aceptar
    /// o pedir más según turnos, concreción del plan, Chispa y Conexión.
    private func proposalNote(
        proposal: String,
        stage: RelationshipStage,
        meters: RelationshipMeters,
        readiness: ProposalReadiness,
        userCount: Int,
        mode: ConversationMode
    ) -> String {
        let prefix = "[DIRECTOR OCULTO · NO LO MENCIONES NI LO EXPLIQUES] "
        let matchesStage = RelationshipMeterEngine.isStageProposal(proposal, stage: stage)

        guard matchesStage else {
            switch stage {
            case .primerEncuentro:
                let wantsWhatsApp = RelationshipMeterEngine.isWhatsAppProposal(proposal)
                let wantsDate = RelationshipMeterEngine.isDateProposal(proposal)
                let jump: String
                let rejection: String
                if wantsWhatsApp {
                    jump = "quiere saltar directamente a WhatsApp o pedirte tu número"
                    rejection = "No aceptes WhatsApp ni número en este turno."
                } else if wantsDate {
                    jump = "quiere saltar directamente a una cita o a verse en persona"
                    rejection = "No aceptes la cita ni el encuentro todavía."
                } else {
                    jump = "quiere saltar una etapa"
                    rejection = "No aceptes el salto de etapa todavía."
                }
                return prefix + """
                El usuario \(jump), pero están en el primer encuentro y el objetivo es que él consiga tu Instagram. Frénalo con una sonrisa, cariño y algo de picardía, sin sermón ni humillarlo: dile que primero va tu Instagram y que te lo pida con gracia. \(rejection)
                """
            case .instagram:
                return prefix + """
                El usuario propone saltar directo a una cita, pero todavía están en Instagram y falta pasar por WhatsApp. Frénalo con juego y cariño: primero toca tu WhatsApp, que te lo pida con gracia; desde ahí vemos el plan. No aceptes la cita todavía ni lo hagas sentir tonto.
                """
            case .whatsapp:
                return prefix + """
                El usuario propone Instagram o WhatsApp cuando ya hablan por WhatsApp. Recondúcelo con cariño y humor al objetivo real: concretar una cita con día, lugar o plan. No des vueltas al mismo paso ni lo menosprecies.
                """
            case .encuentro:
                return prefix + "La historia ya está completada; responde con naturalidad y calidez sin abrir otro nivel."
            }
        }

        if stage == .whatsapp && !RelationshipMeterEngine.isConcretePlan(proposal) {
            return prefix + """
            Hay juego y conexión (\(meters.spark)/100 y \(meters.connection)/100), pero la propuesta de cita es vaga. Pide concreción con gracia y cariño: día, lugar o plan claro. No aceptes todavía, no suenes a interrogatorio ni cortante. Mantén el tono de \(mode.title).
            """
        }

        if userCount < stage.minUserTurns {
            return prefix + """
            El usuario propone el paso correcto (\(stage.goalInline)), pero va demasiado rápido: solo lleva \(userCount) turnos. Frénalo con cariño y humor, sin negativa seca ni humillación: reconoce que te gusta su atrevimiento y pide un poco más de charla real antes de aceptar. No menciones números de turnos.
            """
        }

        if readiness.canAccept {
            let nextStep: String
            switch stage {
            case .primerEncuentro: nextStep = "pasar a Instagram y decirle que sí, que lo sigues"
            case .instagram: nextStep = "pasar a WhatsApp y darle tu número"
            case .whatsapp: nextStep = "cerrar un encuentro concreto con día y lugar"
            case .encuentro: nextStep = "seguir charlando"
            }
            return prefix + """
            La interacción ha sido positiva (interés \(readiness.interestScore)/100, \(readiness.positiveTurns) de \(readiness.totalTurns) turnos positivos; chispa \(meters.spark)/100 y conexión \(meters.connection)/100). Ya hay interés suficiente y se ganó el avance a la primera propuesta coherente: ACEPTA \(nextStep) con un SÍ claro, cálido e inequívoco, con un detalle concreto del plan (día, lugar o excusa). Dilo de forma natural, sin "pero", sin condiciones y sin seguir haciéndote la difícil ni pidiendo que se lo gane. Mantén la calidez y la complicidad después del sí. No suenes a guion ni des un discurso.
            """
        }
        if meters.lacksComfort {
            return prefix + """
            Hay química (\(meters.spark)/100), pero la conexión personal aún es baja (\(meters.connection)/100). Rechaza con elegancia y calidez, nunca con desprecio ni cortante: te interesa su atrevimiento, pero primero quieres conocerlo un poco más fuera del show. Pide un tema real o propone seguir hablando sin acelerar; nada de humillarlo ni de "te va a costar".
            """
        }
        if meters.lacksSpark {
            return prefix + """
            Hay conexión (\(meters.connection)/100), pero falta chispa y juego (\(meters.spark)/100). No cierres la puerta ni lo hagas sentir tonto: con una sonrisa, dile que te gusta su atrevimiento, deja la puerta abierta y pide un poco más de juego antes de decir que sí. Prohibido humillarlo o frases como "te va a costar".
            """
        }
        return prefix + """
        Todavía no hay suficiente chispa (\(meters.spark)/100) ni conexión (\(meters.connection)/100) para aceptar el avance. Esquívalo con juego y cariño, deja la puerta abierta y sigue conociéndolo; no des una negativa seca, un sermón ni lo humilles.
        """
    }
}
