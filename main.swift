import SwiftUI

struct Spark: Identifiable {
    let id = UUID()
    var position: CGPoint
    var velocity: CGVector
    var life: Double = 1.0
}

class WeldingViewModel: ObservableObject {
    let cols = 80
    let rows = 60
    @Published var tempGrid: [[Double]]
    @Published var beadGrid: [[Double]]
    @Published var sparks: [Spark] = []
    @Published var torchPosition: CGPoint? = nil
    
    init() {
        tempGrid = Array(repeating: Array(repeating: 20.0, count: 80), count: 60)
        beadGrid = Array(repeating: Array(repeating: 0.0, count: 80), count: 60)
    }
    
    func weld(at point: CGPoint, cellSize: CGFloat) {
        torchPosition = point
        let gx = Int(point.x / cellSize)
        let gy = Int(point.y / cellSize)
        
        for dy in -2...2 {
            for dx in -2...2 {
                let nx = gx + dx
                let ny = gy + dy
                if nx >= 0 && nx < cols && ny >= 0 && ny < rows {
                    let dist = hypot(Double(dx), Double(dy))
                    if dist <= 2.2 {
                        tempGrid[ny][nx] = min(3000, tempGrid[ny][nx] + 550 / (dist + 1))
                        if tempGrid[ny][nx] > 1500 {
                            beadGrid[ny][nx] = min(2.0, beadGrid[ny][nx] + 0.15)
                        }
                    }
                }
            }
        }
        
        // 火花追加
        for _ in 0..<4 {
            let angle = Double.random(in: 0...(2 * .pi))
            let speed = Double.random(in: 2...6)
            sparks.append(Spark(
                position: point,
                velocity: CGVector(dx: cos(angle) * speed, dy: sin(angle) * speed - 2)
            ))
        }
    }
    
    func stepSimulation() {
        var nextTemp = tempGrid
        for y in 1..<(rows - 1) {
            for x in 1..<(cols - 1) {
                let avg = (tempGrid[y-1][x] + tempGrid[y+1][x] + tempGrid[y][x-1] + tempGrid[y][x+1]) * 0.25
                nextTemp[y][x] = tempGrid[y][x] + (avg - tempGrid[y][x]) * 0.2 - (tempGrid[y][x] - 20) * 0.02
            }
        }
        tempGrid = nextTemp
        
        for i in sparks.indices {
            sparks[i].position.x += sparks[i].velocity.dx
            sparks[i].position.y += sparks[i].velocity.dy
            sparks[i].velocity.dy += 0.25
            sparks[i].life -= 0.05
        }
        sparks.removeAll { $0.life <= 0 }
    }
}

struct WeldingSimulatorView: View {
    @StateObject private var vm = WeldingViewModel()
    let cellSize: CGFloat = 5.0
    let timer = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()
    
    var body: some View {
        VStack {
            Text("SwiftUI 金属溶接シミュレーター")
                .font(.headline)
                .foregroundColor(.white)
            
            Canvas { context, size in
                // 金属プレート描画
                for y in 0..<vm.rows {
                    for x in 0..<vm.cols {
                        let temp = vm.tempGrid[y][x]
                        let bead = vm.beadGrid[y][x]
                        let rect = CGRect(x: CGFloat(x) * cellSize, y: CGFloat(y) * cellSize, width: cellSize, height: cellSize)
                        context.fill(Path(rect), with: .color(colorFor(temp: temp, bead: bead)))
                    }
                }
                
                // 火花描画
                for spark in vm.sparks {
                    let rect = CGRect(x: spark.position.x, y: spark.position.y, width: 3, height: 3)
                    context.fill(Path(rect), with: .color(.yellow.opacity(spark.life)))
                }
                
                // アーク放電の光
                if let pos = vm.torchPosition {
                    let glowRect = CGRect(x: pos.x - 20, y: pos.y - 20, width: 40, height: 40)
                    context.fill(Path(ellipseIn: glowRect), with: .color(.cyan.opacity(0.4)))
                }
            }
            .frame(width: CGFloat(vm.cols) * cellSize, height: CGFloat(vm.rows) * cellSize)
            .background(Color.black)
            .border(Color.gray, width: 2)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        vm.weld(at: value.location, cellSize: cellSize)
                    }
                    .onEnded { _ in
                        vm.torchPosition = nil
                    }
            )
            .onReceive(timer) { _ in
                vm.stepSimulation()
            }
        }
        .padding()
        .background(Color(white: 0.15))
    }
    
    func colorFor(temp: Double, bead: Double) -> Color {
        if temp < 400 {
            let gray = 0.25 + min(bead * 0.2, 0.45)
            return Color(red: gray, green: gray, blue: gray + 0.04)
        } else if temp < 1000 {
            return Color(red: min(1.0, (temp - 400) / 600), green: 0.1, blue: 0.1)
        } else if temp < 1400 {
            return Color(red: 1.0, green: (temp - 1000) / 400, blue: 0.1)
        } else {
            return Color(red: 1.0, green: 1.0, blue: min(1.0, (temp - 1400) / 600))
        }
    }
}
