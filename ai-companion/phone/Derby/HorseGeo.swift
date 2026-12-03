// Generated from design/components/derby.js (GEO) by gen-horse.py. Don't edit by hand.

enum HorseGeo {
    struct Leg { let upper: String, lower: String, hoof: String }
    struct Pose { let bob: Double, tilt: Double, tail: String, far: [Leg], near: [Leg] }
    static let poses: [String: Pose] = [
        "still": Pose(bob: 0, tilt: 0, tail: "M33 36 C24 33 17 37 9 35 C15 41 22 43 31 41.5 Z", far: [Leg(upper: "M84.0 46.0 L83.2 61.0", lower: "M83.2 61.0 L82.7 76.0", hoof: "M82.7 76.0 L82.6 78.6"), Leg(upper: "M40.0 42.0 L41.4 57.9", lower: "M41.4 57.9 L42.4 72.9", hoof: "M42.4 72.9 L42.6 75.5")], near: [Leg(upper: "M84.0 46.0 L84.8 61.0", lower: "M84.8 61.0 L85.0 76.0", hoof: "M85.0 76.0 L85.1 78.6"), Leg(upper: "M40.0 42.0 L38.1 57.9", lower: "M38.1 57.9 L38.3 72.9", hoof: "M38.3 72.9 L38.4 75.5")]),
        "gallop-1": Pose(bob: -1.5, tilt: -2, tail: "M33 36 C24 29 14 33 6 31 C12 37 22 43 31 41.5 Z", far: [Leg(upper: "M84.0 46.0 L94.4 56.8", lower: "M94.4 56.8 L107.9 63.4", hoof: "M107.9 63.4 L110.2 64.5"), Leg(upper: "M40.0 42.0 L29.7 54.3", lower: "M29.7 54.3 L16.5 61.3", hoof: "M16.5 61.3 L14.2 62.5")], near: [Leg(upper: "M84.0 46.0 L96.7 53.9", lower: "M96.7 53.9 L111.4 57.1", hoof: "M111.4 57.1 L113.9 57.6"), Leg(upper: "M40.0 42.0 L27.4 51.9", lower: "M27.4 51.9 L13.0 56.0", hoof: "M13.0 56.0 L10.5 56.7")]),
        "gallop-2": Pose(bob: 0.5, tilt: 1, tail: "M33 36 C24 34 16 38 8 36 C14 42 22 43 31 41.5 Z", far: [Leg(upper: "M84.0 46.0 L91.5 59.0", lower: "M91.5 59.0 L97.1 72.9", hoof: "M97.1 72.9 L98.1 75.3"), Leg(upper: "M40.0 42.0 L38.3 57.9", lower: "M38.3 57.9 L30.8 70.9", hoof: "M30.8 70.9 L29.5 73.2")], near: [Leg(upper: "M84.0 46.0 L87.1 60.7", lower: "M87.1 60.7 L85.6 75.6", hoof: "M85.6 75.6 L85.3 78.2"), Leg(upper: "M40.0 42.0 L34.0 56.8", lower: "M34.0 56.8 L23.6 67.6", hoof: "M23.6 67.6 L21.8 69.5")]),
        "gallop-3": Pose(bob: -2.5, tilt: 0, tail: "M33 36 C24 36 18 40 10 38 C16 44 22 43 31 41.5 Z", far: [Leg(upper: "M84.0 46.0 L87.1 60.7", lower: "M87.1 60.7 L76.0 70.7", hoof: "M76.0 70.7 L74.0 72.4"), Leg(upper: "M40.0 42.0 L47.5 56.1", lower: "M47.5 56.1 L46.5 71.1", hoof: "M46.5 71.1 L46.3 73.7")], near: [Leg(upper: "M84.0 46.0 L90.6 59.5", lower: "M90.6 59.5 L76.3 64.1", hoof: "M76.3 64.1 L73.8 64.9"), Leg(upper: "M40.0 42.0 L49.9 54.6", lower: "M49.9 54.6 L51.9 69.5", hoof: "M51.9 69.5 L52.3 72.0")]),
        "gallop-4": Pose(bob: 0, tilt: -1, tail: "M33 36 C24 32 15 36 7 34 C13 40 22 43 31 41.5 Z", far: [Leg(upper: "M84.0 46.0 L96.4 54.4", lower: "M96.4 54.4 L109.2 62.3", hoof: "M109.2 62.3 L111.4 63.7"), Leg(upper: "M40.0 42.0 L44.9 57.2", lower: "M44.9 57.2 L46.0 72.2", hoof: "M46.0 72.2 L46.2 74.8")], near: [Leg(upper: "M84.0 46.0 L94.0 57.1", lower: "M94.0 57.1 L101.1 70.4", hoof: "M101.1 70.4 L102.3 72.7"), Leg(upper: "M40.0 42.0 L41.1 58.0", lower: "M41.1 58.0 L38.0 72.6", hoof: "M38.0 72.6 L37.5 75.2")]),
    ]
    static let body = "M34 34 C44 28 62 29 76 29 C82 24 87 17 92 11 L93.5 5.5 L97 10.5 C101 13 106 18 111 23 C114 26 113.5 30.5 109 30.5 C105 30.5 102 28.5 99 26.5 C96 24.5 94.5 25.5 93.5 28.5 C92.5 33 92 38 90 44 C88 50 82 52 76 51 C66 50 54 51 46 50 C38 50 31 46 31 40 C31 37 32 35 34 34 Z"
    static let mane = "M80.5 26.5 l-5.5 1.5 M84.5 21.5 l-5.5 1.5 M88.5 16.5 l-5.5 1.5"
    static let cloth = "M44 31 H59 V46 H44 Z"
    static let torso = "M55.5 28.5 C57.5 20.5 65.5 15.5 73.5 15.5 C77 16 77.5 20 74.5 22.5 C68.5 25.5 63 28.5 55.5 28.5 Z"
    static let jleg = "M60.5 28 L70.5 27.5 L67.5 35.5"
    static let arm = "M71 19.5 L82 25.5"
    static let reins = "M82 25.5 L100.5 23"
}
