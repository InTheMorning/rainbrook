public enum ArtworkMotion {
    public static func animates(frameCount: Int, reduceMotion: Bool, lowPower: Bool) -> Bool {
        frameCount >= 2 && !reduceMotion && !lowPower
    }
}
