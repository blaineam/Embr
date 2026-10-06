//
//  ConfettiView.swift
//  Embr
//
//  Confetti animation for celebrating debt payoff
// 

import Combine
import SwiftUI

enum ConfettiPhase {
    case launching
    case falling
}

struct ConfettiPiece: Identifiable {
    let id = UUID()
    let color: Color
    let startX: CGFloat
    let startY: CGFloat
    let launchAngle: CGFloat
    let launchSpeed: CGFloat
    let size: CGFloat
    let shape: ConfettiShape
    let rotationSpeed: Double

    // Falling phase properties
    let swayAmplitude: CGFloat // How far it sways left/right
    let swayFrequency: CGFloat // How fast it sways
    let fallSpeed: CGFloat // How fast it falls
    let swayPhaseOffset: CGFloat // Random starting phase for variety
}

enum ConfettiShape {
    case circle
    case square
    case triangle
}

struct ConfettiView: View {
    @State private var pieces: [ConfettiPiece] = []
    @State private var phases: [UUID: ConfettiPhase] = [:]
    @State private var positions: [UUID: CGPoint] = [:]
    @State private var velocities: [UUID: CGPoint] = [:]
    @State private var rotations: [UUID: Double] = [:]
    @State private var launchTimes: [UUID: Date] = [:]
    @State private var fallStartTimes: [UUID: Date] = [:]
    @State private var fallStartPositions: [UUID: CGPoint] = [:]

    let colors: [Color] = [.red, .orange, .yellow, .green, .blue, .purple, .pink, .mint, .cyan]
    let timer = Timer.publish(every: 0.016, on: .main, in: .common).autoconnect() // ~60 FPS

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                ForEach(pieces) { piece in
                    let position = positions[piece.id] ?? CGPoint(x: piece.startX, y: piece.startY)
                    ConfettiShapeView(shape: piece.shape, color: piece.color, size: piece.size)
                        .rotationEffect(.degrees(rotations[piece.id] ?? 0))
                        .offset(x: position.x, y: position.y)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .onAppear {
                generateConfetti(geometry: geometry)
            }
            .onReceive(timer) { _ in
                updatePositions(geometry: geometry)
            }
        }
        .allowsHitTesting(false)
    }

    private func generateConfetti(geometry: GeometryProxy) {
        #if DEBUG
        // Confetti keeps the app permanently "busy" (60fps timer), which makes
        // XCUITest's wait-for-idle time out. Skip the pieces in UI test mode;
        // the celebration card itself still appears.
        if TestingConfiguration.isUITesting {
            timer.upstream.connect().cancel()
            return
        }
        #endif
        let totalPieces = 300
        let piecesPerCannon = totalPieces / 2
        let launchDuration = 0.3 // Spread the launch over 0.3 seconds

        let now = Date()

        for i in 0..<totalPieces {
            let fromLeft = i < piecesPerCannon
            let cannonIndex = fromLeft ? i : i - piecesPerCannon

            // Stagger launches within each cannon
            let launchDelay = Double(cannonIndex) / Double(piecesPerCannon) * launchDuration
            let launchTime = now.addingTimeInterval(launchDelay)

            // Cannons positioned at bottom corners
            let startX: CGFloat = fromLeft ? CGFloat.random(in: 0...50) : CGFloat.random(in: geometry.size.width - 50...geometry.size.width)
            let startY: CGFloat = geometry.size.height

            // Cone/triangular spread
            // Left cannon: shoots towards top right (30-90 degrees from horizontal)
            // Right cannon: shoots towards top left (90-150 degrees from horizontal)
            let baseAngle: CGFloat = fromLeft ? 60 : 120 // Center of cone - angled more upward
            let coneSpread: CGFloat = 30 // ±30 degrees
            let launchAngle = (baseAngle + CGFloat.random(in: -coneSpread...coneSpread)) * .pi / 180

            // Random launch speed for variety
            let launchSpeed = CGFloat.random(in: 700...1200)

            let piece = ConfettiPiece(
                color: colors.randomElement()!,
                startX: startX,
                startY: startY,
                launchAngle: launchAngle,
                launchSpeed: launchSpeed,
                size: CGFloat.random(in: 8...16),
                shape: [ConfettiShape.circle, .square, .triangle].randomElement()!,
                rotationSpeed: Double.random(in: -360...360),
                swayAmplitude: CGFloat.random(in: 30...80),
                swayFrequency: CGFloat.random(in: 1.5...3.5),
                fallSpeed: CGFloat.random(in: 80...150),
                swayPhaseOffset: CGFloat.random(in: 0...(.pi * 2))
            )

            pieces.append(piece)
            phases[piece.id] = .launching
            positions[piece.id] = CGPoint(x: startX, y: startY)

            // Initial velocity based on launch angle and speed
            let velocityX = cos(piece.launchAngle) * piece.launchSpeed
            let velocityY = -sin(piece.launchAngle) * piece.launchSpeed // Negative because y increases downward
            velocities[piece.id] = CGPoint(x: velocityX, y: velocityY)

            rotations[piece.id] = Double.random(in: 0...360)
            launchTimes[piece.id] = launchTime
        }
    }

    private func updatePositions(geometry: GeometryProxy) {
        let deltaTime: CGFloat = 0.016 // ~60 FPS
        let gravity: CGFloat = 500 // Gravity for launch phase
        let topThreshold = geometry.size.height * 0.15 // Switch to falling when near top
        let now = Date()

        for piece in pieces {
            guard let phase = phases[piece.id],
                  var position = positions[piece.id],
                  var velocity = velocities[piece.id],
                  let rotation = rotations[piece.id],
                  let launchTime = launchTimes[piece.id] else { continue }

            // Don't move piece until its launch time
            if now < launchTime {
                continue
            }

            switch phase {
            case .launching:
                // Apply gravity during launch
                velocity.y += gravity * deltaTime

                // Update position
                position.x += velocity.x * deltaTime
                position.y += velocity.y * deltaTime

                // Check if we've reached the top threshold
                if position.y <= topThreshold {
                    // Switch to falling phase
                    phases[piece.id] = .falling
                    fallStartTimes[piece.id] = now
                    fallStartPositions[piece.id] = position
                }

            case .falling:
                guard let fallStartTime = fallStartTimes[piece.id],
                      let fallStartPosition = fallStartPositions[piece.id] else { continue }

                let timeSinceFallStart = now.timeIntervalSince(fallStartTime)

                // Falling leaf pattern: gentle downward drift with sinusoidal horizontal sway
                let swayX = piece.swayAmplitude * sin(piece.swayFrequency * CGFloat(timeSinceFallStart) + piece.swayPhaseOffset)

                position.x = fallStartPosition.x + swayX
                position.y = fallStartPosition.y + piece.fallSpeed * CGFloat(timeSinceFallStart)
            }

            // Update rotation continuously
            rotations[piece.id] = rotation + piece.rotationSpeed * Double(deltaTime)

            // Update stored values
            positions[piece.id] = position
            velocities[piece.id] = velocity

            // Remove pieces that have fallen off screen
            if position.y > geometry.size.height + 50 {
                positions.removeValue(forKey: piece.id)
                velocities.removeValue(forKey: piece.id)
                rotations.removeValue(forKey: piece.id)
                phases.removeValue(forKey: piece.id)
                launchTimes.removeValue(forKey: piece.id)
                fallStartTimes.removeValue(forKey: piece.id)
                fallStartPositions.removeValue(forKey: piece.id)
            }
        }

        // Clean up pieces that are done
        pieces.removeAll { piece in
            positions[piece.id] == nil
        }

        // Once every piece has fallen off screen, stop the 60fps timer so the
        // view doesn't keep the main thread busy while the card is on screen.
        if pieces.isEmpty {
            timer.upstream.connect().cancel()
        }
    }
}

struct ConfettiShapeView: View {
    let shape: ConfettiShape
    let color: Color
    let size: CGFloat

    var body: some View {
        Group {
            switch shape {
            case .circle:
                Circle()
                    .fill(color)
                    .frame(width: size, height: size)
            case .square:
                Rectangle()
                    .fill(color)
                    .frame(width: size, height: size)
            case .triangle:
                Triangle()
                    .fill(color)
                    .frame(width: size, height: size)
            }
        }
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct CelebrationView: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            // Background overlay
            Color.black.opacity(0.3)
                .edgesIgnoringSafeArea(.all)

            // Confetti layer
            ConfettiView()

            // Message card
            VStack(spacing: 20) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 80))
                    .foregroundColor(.green)

                Text(message)
                    .accessibilityIdentifier("celebration.message")
                    .font(.title2)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)
                    .padding()

                Button(action: onDismiss) {
                    Text("Continue")
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding()
                        .frame(maxWidth: 200)
                        .background(Color.blue)
                        .cornerRadius(10)
                }
                .accessibilityIdentifier("celebration.continue")
            }
            .padding(30)
            .background(Color(uiColor: .systemBackground))
            .cornerRadius(20)
            .shadow(radius: 20)
            .padding(40)
        }
    }
}
