public struct VideoControls {
    public enum Event {
        case open(isPlaying: Bool, assistiveControlIsOn: Bool)
        case tap
        case useControl
        case dragChanged(Bool)
        case playbackChanged(isPlaying: Bool)
        case assistiveControlChanged(isOn: Bool)
        case time
    }

    public private(set) var isVisible = true
    public private(set) var deadline: ContinuousClock.Instant?
    private var isPlaying = false
    private var isDragging = false
    private var assistiveControlIsOn = false

    public init() {}

    public mutating func handle(_ event: Event, at now: ContinuousClock.Instant) {
        switch event {
        case let .open(isPlaying, assistiveControlIsOn):
            self.isPlaying = isPlaying
            self.assistiveControlIsOn = assistiveControlIsOn
            isDragging = false
            isVisible = true
        case .tap:
            isVisible.toggle()
        case .useControl:
            break
        case .dragChanged(let isDragging):
            self.isDragging = isDragging
        case .playbackChanged(let isPlaying):
            self.isPlaying = isPlaying
            if !isPlaying { isVisible = true }
        case .assistiveControlChanged(let isOn):
            assistiveControlIsOn = isOn
            if isOn { isVisible = true }
        case .time:
            guard let deadline, now >= deadline else { return }
            isVisible = false
        }

        deadline = isVisible && isPlaying && !isDragging && !assistiveControlIsOn
            ? now.advanced(by: .seconds(3)) : nil
    }
}
