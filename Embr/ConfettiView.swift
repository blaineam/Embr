//
//  ConfettiView.swift
//  Embr
//
//  Confetti animation for celebrating debt payoff
//

import SwiftUI

struct ConfettiPiece: Identifiable {
    let id = UUID()
    let color: Color
    let startX: CGFloat
    let velocityX: CGFloat
    let velocityY: CGFloat
    let rotation: Double
    let rotationSpeed: Double
    let size: CGFloat
    let shape: ConfettiShape
}

enum ConfettiShape {
    case circle
    case square
    case triangle
}

struct ConfettiView: View {
    @State private var pieces: [ConfettiPiece] = []
    @State private var positions: [UUID: CGPoint] = [:]
    @State private var rotations: [UUID: Double] = [:]

    let colors: [Color] = [.red, .orange, .yellow, .green, .blue, .purple, .pink, .mint, .cyan]
    let timer = Timer.publish(every: 0.016, on: .main, in: .common).autoconnect() // ~60 FPS

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(pieces) { piece in
                    ConfettiShapeView(shape: piece.shape, color: piece.color, size: piece.size)
                        .position(positions[piece.id] ?? CGPoint(x: piece.startX, y: geometry.size.height))
                        .rotationEffect(.degrees(rotations[piece.id] ?? 0))
                }
            }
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
        let totalPieces = 300
        let piecesPerSide = totalPieces / 2

        for i in 0..<totalPieces {
            let fromLeft = i < piecesPerSide
            let startX: CGFloat = fromLeft ? geometry.size.width * 0.1 : geometry.size.width * 0.9

            // Random spread angle (shoot upward and outward)
            let baseAngle: Double = fromLeft ? 60 : 120 // degrees
            let angleVariation = Double.random(in: -25...25)
            let launchAngle = (baseAngle + angleVariation) * .pi / 180

            // Random velocity
            let speed = CGFloat.random(in: 800...1400)
            let velocityX = cos(launchAngle) * speed
            let velocityY = -sin(launchAngle) * speed // Negative because y increases downward

            let piece = ConfettiPiece(
                color: colors.randomElement()!,
                startX: startX,
                velocityX: velocityX,
                velocityY: velocityY,
                rotation: Double.random(in: 0...360),
                rotationSpeed: Double.random(in: -720...720),
                size: CGFloat.random(in: 8...14),
                shape: [ConfettiShape.circle, .square, .triangle].randomElement()!
            )

            pieces.append(piece)
            positions[piece.id] = CGPoint(x: startX, y: geometry.size.height)
            rotations[piece.id] = piece.rotation
        }
    }

    private func updatePositions(geometry: GeometryProxy) {
        let gravity: CGFloat = 1200 // pixels per second squared
        let deltaTime: CGFloat = 0.016 // ~60 FPS

        for piece in pieces {
            guard var position = positions[piece.id],
                  let rotation = rotations[piece.id] else { continue }

            // Calculate time since start (approximate based on position)
            let timeSinceStart = (geometry.size.height - position.y) / abs(piece.velocityY)

            // Physics: position = initial + velocity*time + 0.5*acceleration*time^2
            let newY = geometry.size.height + piece.velocityY * timeSinceStart + 0.5 * gravity * timeSinceStart * timeSinceStart
            let newX = piece.startX + piece.velocityX * timeSinceStart

            position = CGPoint(x: newX, y: newY)
            positions[piece.id] = position

            // Update rotation
            rotations[piece.id] = rotation + piece.rotationSpeed * Double(deltaTime)

            // Remove pieces that have fallen off screen
            if position.y > geometry.size.height + 50 {
                positions.removeValue(forKey: piece.id)
                rotations.removeValue(forKey: piece.id)
            }
        }

        // Clean up pieces that are done
        pieces.removeAll { piece in
            positions[piece.id] == nil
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
            }
            .padding(30)
            .background(Color(uiColor: .systemBackground))
            .cornerRadius(20)
            .shadow(radius: 20)
            .padding(40)
        }
    }
}
