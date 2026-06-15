//
//  SoundEffectHelper.swift
//  Fit Kate
//
//  Created by Dragomir Mindrescu on 15.06.2026.
//
//

import Foundation

enum AppSound: String, CaseIterable {
    case achievement = "achievement"
    case alertBell = "alert_bell"
    case bikeBell = "bike_bell"
    case boxingBell = "boxing_bell"
    case boxingIntro = "boxing_intro"
    case cowbell = "cowbell"
    case fightIntro = "fight_intro"
    case roundStart = "round_start"

    var fileExtension: String {
        switch self {
        case .achievement, .alertBell, .bikeBell, .cowbell:
            "wav"
        case .boxingBell, .boxingIntro, .fightIntro, .roundStart:
            "mp3"
        }
    }

    func url(in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: rawValue, withExtension: fileExtension)
    }
}
