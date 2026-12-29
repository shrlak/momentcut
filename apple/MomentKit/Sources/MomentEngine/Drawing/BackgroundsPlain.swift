import Foundation

/// The Moment Cut base frames: one plain paper colour. The first five are shared by every edition, the last four belong to the basic edition.
let BGS_PLAIN: [Background] = [
    background("mcb_ivory", nil, "기본 아이보리", "#1f1c2b", "#57505d") { ctx, L, _ in paintAll(ctx, L, "#f6efe3") },
    background("mcb_ink", nil, "기본 잉크", "#fbf6ec", "#d8cfc2") { ctx, L, _ in paintAll(ctx, L, "#1f1c2b") },
    background("mcb_claret", nil, "기본 클라렛", "#fbf6ec", "#f1d9d4") { ctx, L, _ in paintAll(ctx, L, "#7e2230") },
    background("mcb_sage", nil, "기본 세이지", "#22301f", "#3d4a39") { ctx, L, _ in paintAll(ctx, L, "#c9d3bf") },
    background("mcb_sky", nil, "기본 스카이", "#1c2a40", "#38475e") { ctx, L, _ in paintAll(ctx, L, "#cfdeec") },
    background("mcb_white", "basic", "기본 화이트", "#1f1c2b", "#57505d") { ctx, L, _ in paintAll(ctx, L, "#ffffff") },
    background("mcb_black", "basic", "기본 블랙", "#fbf6ec", "#d6d0c6") { ctx, L, _ in paintAll(ctx, L, "#141414") },
    background("mcb_blush", "basic", "기본 블러시", "#3a1f26", "#6a4a50") { ctx, L, _ in paintAll(ctx, L, "#f2d9d7") },
    background("mcb_butter", "basic", "기본 버터", "#33290f", "#5c5130") { ctx, L, _ in paintAll(ctx, L, "#f5e8bf") },
]
