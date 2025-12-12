// MultiverseApp.swift
// VisionPro Spatial Color Matching Game
// ======================================

import SwiftUI
import RealityKit
import RealityKitContent

@main
struct MultiverseApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        
        ImmersiveSpace(id: "MultiverseSpace") {
            MultiverseView()
        }
    }
}

// MARK: - Content View

struct ContentView: View {
    @Environment(\.openImmersiveSpace) var openImmersiveSpace
    @Environment(\.dismissImmersiveSpace) var dismissImmersiveSpace
    
    @State private var gameSize: Int = 4
    @State private var showingGame = false
    
    var body: some View {
        VStack(spacing: 40) {
            Text("Multiverse Color Game")
                .font(.extraLargeTitle)
            
            Text("Match verses by chromatic fingerprint")
                .font(.title2)
                .foregroundColor(.secondary)
            
            VStack(spacing: 20) {
                Stepper("Grid Size: \(gameSize)×\(gameSize)", value: $gameSize, in: 3...6)
                    .frame(width: 300)
                
                Button("Enter Multiverse") {
                    Task {
                        await openImmersiveSpace(id: "MultiverseSpace")
                        showingGame = true
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding()
            
            if showingGame {
                Button("Exit Multiverse") {
                    Task {
                        await dismissImmersiveSpace()
                        showingGame = false
                    }
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(60)
    }
}

// MARK: - Multiverse View (Immersive)

struct MultiverseView: View {
    @State private var game = MultiverseGame(size: 4)
    @State private var selectedCell: (Int, Int)? = nil
    
    var body: some View {
        RealityView { content in
            // Create the verse grid
            let grid = createVerseGrid()
            content.add(grid)
        } update: { content in
            // Update colors when game state changes
            updateVerseColors(content: content)
        }
        .gesture(
            SpatialTapGesture()
                .targetedToAnyEntity()
                .onEnded { value in
                    handleTap(on: value.entity)
                }
        )
    }
    
    private func createVerseGrid() -> Entity {
        let gridEntity = Entity()
        
        let spacing: Float = 0.15
        let offset = Float(game.size - 1) * spacing / 2
        
        for i in 0..<game.size {
            for j in 0..<game.size {
                let verse = game.grid[i][j]
                let sphere = createVerseSphere(verse: verse, row: i, col: j)
                
                sphere.position = SIMD3<Float>(
                    Float(j) * spacing - offset,
                    Float(game.size - 1 - i) * spacing - offset,
                    -1.5
                )
                
                gridEntity.addChild(sphere)
            }
        }
        
        // Position the grid in front of the user
        gridEntity.position = SIMD3<Float>(0, 1.5, -2)
        
        return gridEntity
    }
    
    private func createVerseSphere(verse: Verse?, row: Int, col: Int) -> Entity {
        let mesh = MeshResource.generateSphere(radius: 0.05)
        
        let color: UIColor
        if let v = verse, !v.resolved {
            color = UIColor(
                red: CGFloat(v.color.0),
                green: CGFloat(v.color.1),
                blue: CGFloat(v.color.2),
                alpha: 1.0
            )
        } else {
            color = .black.withAlphaComponent(0.3)
        }
        
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: color)
        material.roughness = 0.3
        material.metallic = 0.8
        
        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.name = "verse_\(row)_\(col)"
        
        // Enable tap gestures
        entity.components[InputTargetComponent.self] = InputTargetComponent()
        entity.generateCollisionShapes(recursive: false)
        
        return entity
    }
    
    private func updateVerseColors(content: RealityViewContent) {
        // Update sphere colors based on game state
        for i in 0..<game.size {
            for j in 0..<game.size {
                if let entity = content.entities.first?.findEntity(named: "verse_\(i)_\(j)") as? ModelEntity {
                    let verse = game.grid[i][j]
                    
                    let color: UIColor
                    if let v = verse, !v.resolved {
                        color = UIColor(
                            red: CGFloat(v.color.0),
                            green: CGFloat(v.color.1),
                            blue: CGFloat(v.color.2),
                            alpha: 1.0
                        )
                    } else {
                        color = .black.withAlphaComponent(0.3)
                    }
                    
                    var material = PhysicallyBasedMaterial()
                    material.baseColor = .init(tint: color)
                    material.roughness = 0.3
                    material.metallic = 0.8
                    
                    entity.model?.materials = [material]
                }
            }
        }
    }
    
    private func handleTap(on entity: Entity) {
        // Parse entity name to get row/col
        let components = entity.name.split(separator: "_")
        guard components.count == 3,
              let row = Int(components[1]),
              let col = Int(components[2]) else {
            return
        }
        
        if let selected = selectedCell {
            // Try to make a move
            let success = game.makeMove(
                from: (selected.0, selected.1),
                to: (row, col)
            )
            
            if success {
                // Provide haptic feedback
                // Play merge sound
            }
            
            selectedCell = nil
        } else {
            // Select this cell
            selectedCell = (row, col)
            // Highlight selected cell
        }
    }
}

// MARK: - Game Model (Simplified from Gay.jl)

struct Verse {
    let id: UInt64
    let name: String
    var fingerprint: UInt64
    var color: (Float, Float, Float)
    var resolved: Bool
    var assets: [String: Double]
    let seed: UInt64
    
    init(name: String, seed: UInt64) {
        self.seed = seed
        self.id = MultiverseGame.splitmix64(seed ^ UInt64(name.hashValue))
        self.name = name
        self.fingerprint = MultiverseGame.splitmix64(id)
        self.color = MultiverseGame.hashColor(seed: seed, fp: fingerprint)
        self.resolved = false
        self.assets = [:]
    }
}

class MultiverseGame: ObservableObject {
    let size: Int
    var grid: [[Verse?]]
    var moves: Int = 0
    var score: Double = 0
    var won: Bool = false
    let seed: UInt64
    
    static let GAY_SEED: UInt64 = 0x9e3779b97f4a7c15
    
    init(size: Int, seed: UInt64 = GAY_SEED) {
        self.size = size
        self.seed = seed
        self.grid = []
        
        var s = seed
        for i in 0..<size {
            var row: [Verse?] = []
            for j in 0..<size {
                s = Self.splitmix64(s)
                let verse = Verse(name: "V_\(i)_\(j)", seed: s)
                row.append(verse)
            }
            grid.append(row)
        }
    }
    
    static func splitmix64(_ x: UInt64) -> UInt64 {
        var z = x &+ 0x9e3779b97f4a7c15
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }
    
    static func hashColor(seed: UInt64, fp: UInt64) -> (Float, Float, Float) {
        let h = splitmix64(seed ^ fp)
        let r = Float((h >> 0) & 0xFFFF) / 65535.0
        let g = Float((h >> 16) & 0xFFFF) / 65535.0
        let b = Float((h >> 32) & 0xFFFF) / 65535.0
        return (r, g, b)
    }
    
    func fingerprintCompatibility(_ v1: Verse, _ v2: Verse) -> Double {
        let xorFp = v1.fingerprint ^ v2.fingerprint
        let hamming = xorFp.nonzeroBitCount
        return 1.0 - Double(hamming) / 64.0
    }
    
    func makeMove(from: (Int, Int), to: (Int, Int)) -> Bool {
        // Check bounds
        guard from.0 >= 0, from.0 < size, from.1 >= 0, from.1 < size,
              to.0 >= 0, to.0 < size, to.1 >= 0, to.1 < size else {
            return false
        }
        
        // Check adjacency
        guard abs(from.0 - to.0) + abs(from.1 - to.1) == 1 else {
            return false
        }
        
        guard var v1 = grid[from.0][from.1],
              let v2 = grid[to.0][to.1],
              !v1.resolved, !v2.resolved else {
            return false
        }
        
        // Check compatibility
        let compat = fingerprintCompatibility(v1, v2)
        guard compat >= 0.3 else {
            return false
        }
        
        // Merge
        let mergedFp = v1.fingerprint ^ v2.fingerprint
        v1.fingerprint = mergedFp
        v1.color = Self.hashColor(seed: seed, fp: mergedFp)
        
        grid[from.0][from.1] = v1
        grid[to.0][to.1] = nil
        
        moves += 1
        score += compat * 100.0
        
        // Check win
        var activeCount = 0
        for row in grid {
            for verse in row {
                if verse != nil && !verse!.resolved {
                    activeCount += 1
                }
            }
        }
        
        if activeCount == 1 {
            won = true
        }
        
        return true
    }
}

#Preview {
    ContentView()
}
