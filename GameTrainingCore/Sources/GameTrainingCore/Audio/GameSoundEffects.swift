import Foundation
import AVFoundation
#if os(iOS)
import UIKit
import AudioToolbox
#endif

/// Generador y reproductor de efectos de sonido procedurales para Game Train.
/// Produce beeps y chimes de alta fidelidad directamente en memoria PCM (WAV) sin dependencias de archivos externos.
@MainActor
public final class GameSoundEffects: NSObject, AVAudioPlayerDelegate {
    public static let shared = GameSoundEffects()
    
    private var activePlayers: [AVAudioPlayer] = []
    
    // Caché de audio generado
    private lazy var tickSoundData: Data = Self.generateToneWavData(frequency: 880.0, duration: 0.08, attack: 0.005, decay: 0.02)
    private lazy var startSoundData: Data = Self.generateToneWavData(frequency: 1250.0, duration: 0.40, attack: 0.01, decay: 0.06)
    private lazy var finishSoundData: Data = Self.generateArpeggioWavData(frequencies: [659.25, 880.0, 1046.50], noteDuration: 0.14)
    
    // Tonos melódicos ascendentes para palabras reconocidas (1 a 4)
    private lazy var wordAcceptedData1: Data = Self.generateToneWavData(frequency: 587.33, duration: 0.12, attack: 0.005, decay: 0.05) // D5
    private lazy var wordAcceptedData2: Data = Self.generateToneWavData(frequency: 659.25, duration: 0.12, attack: 0.005, decay: 0.05) // E5
    private lazy var wordAcceptedData3: Data = Self.generateToneWavData(frequency: 783.99, duration: 0.12, attack: 0.005, decay: 0.05) // G5
    private lazy var wordAcceptedData4: Data = Self.generateToneWavData(frequency: 880.00, duration: 0.12, attack: 0.005, decay: 0.05) // A5
    
    // Tonos de control por voz
    private lazy var pauseToneData: Data = Self.generateToneWavData(frequency: 440.0, duration: 0.16, attack: 0.01, decay: 0.08)
    private lazy var resumeToneData: Data = Self.generateToneWavData(frequency: 880.0, duration: 0.16, attack: 0.01, decay: 0.08)
    private lazy var commandSuccessData: Data = Self.generateToneWavData(frequency: 1046.50, duration: 0.15, attack: 0.005, decay: 0.06)
    
    private override init() {
        super.init()
    }
    
    // MARK: - API Pública de Efectos
    
    /// Reproduce un tono melódico cristalino ascendente cada vez que el motor valida una nueva palabra de respuesta
    public func playWordAcceptedTone(index: Int) {
        let data: Data
        switch index {
        case 1: data = wordAcceptedData1
        case 2: data = wordAcceptedData2
        case 3: data = wordAcceptedData3
        default: data = wordAcceptedData4
        }
        playSound(data: data, volume: 0.85)
        #if os(iOS)
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred()
        #endif
    }
    
    /// Reproduce un tono suave descendente al pausar por voz o botón
    public func playPauseSound() {
        playSound(data: pauseToneData, volume: 0.80)
        #if os(iOS)
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred()
        #endif
    }
    
    /// Reproduce un tono suave ascendente al reanudar la ronda
    public func playResumeSound() {
        playSound(data: resumeToneData, volume: 0.85)
        #if os(iOS)
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred()
        #endif
    }
    
    /// Reproduce un chime afirmativo cuando se detecta un comando por voz (ej. "siguiente", "vamos")
    public func playCommandSuccessSound() {
        playSound(data: commandSuccessData, volume: 0.90)
        #if os(iOS)
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
        #endif
    }
    
    /// Reproduce un pitido corto para cada segundo de la cuenta regresiva (3... 2... 1...)
    public func playCountdownTick() {
        playSound(data: tickSoundData, volume: 0.85)
        #if os(iOS)
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred()
        #endif
    }
    
    /// Reproduce un pitido largo y afirmativo al iniciar la ronda ("¡Acción!")
    public func playRoundStartBeep() {
        playSound(data: startSoundData, volume: 1.0)
        #if os(iOS)
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
        #endif
    }
    
    /// Reproduce un sonido/chime de finalización cuando se acaba el tiempo o se completan las 5 palabras
    public func playRoundFinishSound() {
        playSound(data: finishSoundData, volume: 1.0)
        #if os(iOS)
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.warning)
        #endif
    }
    
    // MARK: - Reproducción Interna de Audio
    private func playSound(data: Data, volume: Float) {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        if session.category != .playAndRecord {
            do {
                try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetooth, .mixWithOthers])
                try session.setActive(true)
            } catch {
                // Sesión ya activa o gestionada
            }
        }
        #endif
        
        do {
            let player = try AVAudioPlayer(data: data)
            player.delegate = self
            player.volume = volume
            player.prepareToPlay()
            player.play()
            activePlayers.append(player)
        } catch {
            GameLogger.tts("⚠️ No se pudo reproducir efecto de sonido: \(error.localizedDescription)")
        }
    }
    
    public nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.activePlayers.removeAll { $0 === player }
        }
    }
    
    // MARK: - Generación Sintética de Audio PCM (WAV en Memoria)
    
    /// Genera un buffer WAV mono PCM 16-bit a 44100 Hz con envolvente Attack-Decay para evitar clics
    private static func generateToneWavData(frequency: Double, duration: Double, attack: Double, decay: Double) -> Data {
        let sampleRate: Double = 44100.0
        let totalSamples = Int(sampleRate * duration)
        let attackSamples = Int(sampleRate * attack)
        let decaySamples = Int(sampleRate * decay)
        let sustainSamples = max(0, totalSamples - attackSamples - decaySamples)
        
        var samples = [Int16]()
        samples.reserveCapacity(totalSamples)
        
        let maxAmplitude: Double = 28000.0 // Volumen nítido sin clipping
        
        for i in 0..<totalSamples {
            let time = Double(i) / sampleRate
            let rawSin = sin(2.0 * .pi * frequency * time)
            
            // Cálculo de envolvente de volumen
            let envelope: Double
            if i < attackSamples && attackSamples > 0 {
                envelope = Double(i) / Double(attackSamples)
            } else if i >= (attackSamples + sustainSamples) && decaySamples > 0 {
                let decayIndex = i - (attackSamples + sustainSamples)
                envelope = max(0.0, 1.0 - (Double(decayIndex) / Double(decaySamples)))
            } else {
                envelope = 1.0
            }
            
            let sampleVal = Int16(clamping: Int(rawSin * maxAmplitude * envelope))
            samples.append(sampleVal)
        }
        
        return buildWavData(from: samples, sampleRate: Int(sampleRate))
    }
    
    /// Genera un arpegio ascendente suave para finalización/evaluación
    private static func generateArpeggioWavData(frequencies: [Double], noteDuration: Double) -> Data {
        let sampleRate: Double = 44100.0
        var allSamples = [Int16]()
        
        for (index, freq) in frequencies.enumerated() {
            let isLast = (index == frequencies.count - 1)
            let duration = isLast ? (noteDuration * 1.8) : noteDuration
            let totalSamples = Int(sampleRate * duration)
            let attackSamples = Int(sampleRate * 0.01)
            let decaySamples = Int(sampleRate * (isLast ? 0.12 : 0.03))
            let sustainSamples = max(0, totalSamples - attackSamples - decaySamples)
            let maxAmplitude: Double = 26000.0
            
            for i in 0..<totalSamples {
                let time = Double(i) / sampleRate
                let rawSin = sin(2.0 * .pi * freq * time)
                
                let envelope: Double
                if i < attackSamples && attackSamples > 0 {
                    envelope = Double(i) / Double(attackSamples)
                } else if i >= (attackSamples + sustainSamples) && decaySamples > 0 {
                    let decayIndex = i - (attackSamples + sustainSamples)
                    envelope = max(0.0, 1.0 - (Double(decayIndex) / Double(decaySamples)))
                } else {
                    envelope = 1.0
                }
                
                let sampleVal = Int16(clamping: Int(rawSin * maxAmplitude * envelope))
                allSamples.append(sampleVal)
            }
        }
        
        return buildWavData(from: allSamples, sampleRate: Int(sampleRate))
    }
    
    /// Construye el header WAV canónico de 44 bytes para audio PCM
    private static func buildWavData(from samples: [Int16], sampleRate: Int) -> Data {
        var data = Data()
        let numChannels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let byteRate: UInt32 = UInt32(sampleRate * Int(numChannels) * Int(bitsPerSample / 8))
        let blockAlign: UInt16 = UInt16(numChannels * (bitsPerSample / 8))
        let dataSize: UInt32 = UInt32(samples.count * 2)
        let chunkSize: UInt32 = 36 + dataSize
        
        // RIFF Header
        data.append(contentsOf: [UInt8]("RIFF".utf8))
        data.append(contentsOf: withUnsafeBytes(of: chunkSize.littleEndian) { Array($0) })
        data.append(contentsOf: [UInt8]("WAVE".utf8))
        
        // fmt subchunk
        data.append(contentsOf: [UInt8]("fmt ".utf8))
        let subchunk1Size: UInt32 = 16
        data.append(contentsOf: withUnsafeBytes(of: subchunk1Size.littleEndian) { Array($0) })
        let audioFormat: UInt16 = 1 // PCM
        data.append(contentsOf: withUnsafeBytes(of: audioFormat.littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: numChannels.littleEndian) { Array($0) })
        let sampleRateU32 = UInt32(sampleRate)
        data.append(contentsOf: withUnsafeBytes(of: sampleRateU32.littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: byteRate.littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: blockAlign.littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: bitsPerSample.littleEndian) { Array($0) })
        
        // data subchunk
        data.append(contentsOf: [UInt8]("data".utf8))
        data.append(contentsOf: withUnsafeBytes(of: dataSize.littleEndian) { Array($0) })
        
        // PCM Samples
        for sample in samples {
            let le = sample.littleEndian
            data.append(contentsOf: withUnsafeBytes(of: le) { Array($0) })
        }
        
        return data
    }
}
