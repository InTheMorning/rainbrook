import Foundation

/// ADR 0041 item 10: the grain tile uses the SVG 1.1 section 15.21 reference algorithm.
public enum GrainTile {
    public static let svg = "<svg xmlns='http://www.w3.org/2000/svg' width='240' height='240'><filter id='n'><feTurbulence type='fractalNoise' baseFrequency='.85' numOctaves='3' stitchTiles='stitch'/><feColorMatrix type='saturate' values='0'/></filter><rect width='100%' height='100%' filter='url(#n)'/></svg>"

    public struct Pixels: Equatable, Sendable {
        public let width: Int
        public let height: Int
        public let rgba: [UInt8]
    }

    public static func pixels(svg: String) -> Pixels? {
        guard let root = attributes("svg", in: svg),
              let turbulence = attributes("feTurbulence", in: svg),
              let matrix = attributes("feColorMatrix", in: svg),
              let width = Int(root["width"] ?? ""), let height = Int(root["height"] ?? ""),
              width > 0, height > 0, width <= 4096, height <= 4096,
              matrix["type"] == "saturate", let saturation = Double(matrix["values"] ?? "1"),
              saturation.isFinite, saturation >= 0,
              let seed = Double(turbulence["seed"] ?? "0"), seed.isFinite,
              abs(seed) < Double(Int.max),
              let octaves = Int(turbulence["numOctaves"] ?? "1"), (1 ... 16).contains(octaves)
        else { return nil }
        let kind = turbulence["type"] ?? "turbulence"
        let stitching = turbulence["stitchTiles"] ?? "noStitch"
        guard ["fractalNoise", "turbulence"].contains(kind), ["stitch", "noStitch"].contains(stitching)
        else { return nil }
        let frequencies = (turbulence["baseFrequency"] ?? "0").split { $0.isWhitespace || $0 == "," }
        guard (1 ... 2).contains(frequencies.count),
              let fx = Double(frequencies[0]), let fy = Double(frequencies.last!),
              fx.isFinite, fy.isFinite, fx >= 0, fy >= 0, fx <= 100, fy <= 100
        else { return nil }
        let noise = Noise(seed: Int(seed))
        let stitch = stitching == "stitch"
        func frequency(_ value: Double, _ size: Int) -> Double {
            guard stitch, value != 0 else { return value }
            let low = floor(Double(size) * value) / Double(size)
            let high = ceil(Double(size) * value) / Double(size)
            return value / low < high / value ? low : high
        }
        let frequencyX = frequency(fx, width), frequencyY = frequency(fy, height)
        var bytes: [UInt8] = []
        bytes.reserveCapacity(width * height * 4)
        func byte(_ value: Double) -> UInt8 { UInt8((min(1, max(0, value)) * 255).rounded()) }
        func srgb(_ value: Double) -> Double {
            value <= 0.0031308 ? 12.92 * value : 1.055 * pow(value, 1 / 2.4) - 0.055
        }
        for y in 0 ..< height {
            for x in 0 ..< width {
                var channels: [Double] = []
                for channel in 0 ..< 4 {
                    var px = Double(x) * frequencyX, py = Double(y) * frequencyY
                    var sw = Int(Double(width) * frequencyX + 0.5)
                    var sh = Int(Double(height) * frequencyY + 0.5)
                    var sum = 0.0, ratio = 1.0
                    for _ in 0 ..< octaves {
                        let value = noise.value(channel: channel, x: px, y: py,
                                                width: stitch ? sw : nil, height: stitch ? sh : nil)
                        sum += (kind == "fractalNoise" ? value : abs(value)) / ratio
                        px *= 2
                        py *= 2
                        ratio *= 2
                        sw *= 2
                        sh *= 2
                    }
                    channels.append(min(1, max(0, kind == "fractalNoise" ? sum * 0.5 + 0.5 : sum)))
                }
                let r = channels[0], g = channels[1], b = channels[2], s = saturation
                let colors = [
                    (0.213 + 0.787 * s) * r + (0.715 - 0.715 * s) * g + (0.072 - 0.072 * s) * b,
                    (0.213 - 0.213 * s) * r + (0.715 + 0.285 * s) * g + (0.072 - 0.072 * s) * b,
                    (0.213 - 0.213 * s) * r + (0.715 - 0.715 * s) * g + (0.072 + 0.928 * s) * b
                ]
                bytes.append(contentsOf: colors.map { byte(srgb(min(1, max(0, $0)))) })
                bytes.append(byte(channels[3]))
            }
        }
        return Pixels(width: width, height: height, rgba: bytes)
    }

    private static func attributes(_ element: String, in text: String) -> [String: String]? {
        guard let range = text.range(of: "<" + element + "\\b[^>]*>", options: .regularExpression),
              let expression = try? NSRegularExpression(pattern: "([A-Za-z][A-Za-z0-9:-]*)\\s*=\\s*(['\"])(.*?)\\2")
        else { return nil }
        let tag = String(text[range])
        var result: [String: String] = [:]
        for match in expression.matches(in: tag, range: NSRange(tag.startIndex..., in: tag)) {
            guard let key = Range(match.range(at: 1), in: tag), let value = Range(match.range(at: 3), in: tag)
            else { return nil }
            result[String(tag[key])] = String(tag[value])
        }
        return result
    }

    private struct Noise {
        var lattice = [Int](repeating: 0, count: 514)
        // One flat array for each axis, with 514 values for each channel. Small arrays made a Debug build slow.
        var gradientsX = [Double](repeating: 0, count: 4 * 514)
        var gradientsY = [Double](repeating: 0, count: 4 * 514)

        init(seed: Int) {
            var state = seed <= 0 ? -(seed % 2_147_483_646) + 1 : min(seed, 2_147_483_646)
            func random() -> Int {
                state = 16_807 * (state % 127_773) - 2_836 * (state / 127_773)
                if state <= 0 { state += 2_147_483_647 }
                return state
            }
            for channel in 0 ..< 4 {
                for i in 0 ..< 256 {
                    lattice[i] = i
                    let x = Double(random() % 512 - 256) / 256
                    let y = Double(random() % 512 - 256) / 256
                    let length = sqrt(x * x + y * y)
                    gradientsX[channel * 514 + i] = x / length
                    gradientsY[channel * 514 + i] = y / length
                }
            }
            for i in stride(from: 255, through: 1, by: -1) {
                let j = random() % 256
                lattice.swapAt(i, j)
            }
            for i in 0 ..< 258 {
                lattice[256 + i] = lattice[i]
                for start in stride(from: 0, to: 4 * 514, by: 514) {
                    gradientsX[start + 256 + i] = gradientsX[start + i]
                    gradientsY[start + 256 + i] = gradientsY[start + i]
                }
            }
        }

        func value(channel: Int, x: Double, y: Double, width: Int?, height: Int?) -> Double {
            let tx = x + 4096, ty = y + 4096
            let rx = tx - Double(Int(tx)), ry = ty - Double(Int(ty))
            func wrap(_ position: Int, _ size: Int?) -> Int {
                if let size, position >= 4096 + size { return (position - size) & 255 }
                return position & 255
            }
            let left = lattice[wrap(Int(tx), width)], right = lattice[wrap(Int(tx) + 1, width)]
            let top = wrap(Int(ty), height), bottom = wrap(Int(ty) + 1, height)
            func dot(_ ix: Int, _ iy: Int) -> Double {
                let index = channel * 514 + lattice[(ix == 0 ? left : right) + (iy == 0 ? top : bottom)]
                return (rx - Double(ix)) * gradientsX[index] + (ry - Double(iy)) * gradientsY[index]
            }
            let sx = rx * rx * (3 - 2 * rx), sy = ry * ry * (3 - 2 * ry)
            let a = dot(0, 0) + sx * (dot(1, 0) - dot(0, 0))
            let b = dot(0, 1) + sx * (dot(1, 1) - dot(0, 1))
            return a + sy * (b - a)
        }
    }
}
