enum ShortPlatform {
  tiktok,
  youtubeShorts,
  instagramReels,
  youtubeLong;

  String get label => switch (this) {
    ShortPlatform.tiktok => 'TikTok',
    ShortPlatform.youtubeShorts => 'YouTube Shorts',
    ShortPlatform.instagramReels => 'Instagram Reels',
    ShortPlatform.youtubeLong => 'YouTube Long',
  };

  int get dailyLimit => switch (this) {
    ShortPlatform.tiktok => 5,
    ShortPlatform.youtubeShorts => 5,
    ShortPlatform.instagramReels => 5,
    ShortPlatform.youtubeLong => 2,
  };

  // Rough average length per watched video, used for the earned-time estimate.
  int get estimatedMinutes => switch (this) {
    ShortPlatform.tiktok => 1,
    ShortPlatform.youtubeShorts => 1,
    ShortPlatform.instagramReels => 1,
    ShortPlatform.youtubeLong => 10,
  };

  String get androidPackage => switch (this) {
    ShortPlatform.tiktok => 'com.zhiliaoapp.musically',
    ShortPlatform.youtubeShorts => 'com.google.android.youtube',
    ShortPlatform.instagramReels => 'com.instagram.android',
    ShortPlatform.youtubeLong => 'com.google.android.youtube',
  };

  bool get isShortFeed => this != ShortPlatform.youtubeLong;
}
