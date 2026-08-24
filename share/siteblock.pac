function FindProxyForURL(url, host) {
  host = host.toLowerCase();
  var suffixes = [
    "youtube.com",
    "youtu.be",
    "youtube-nocookie.com",
    "youtubekids.com",
    "googlevideo.com",
    "ytimg.com",
    "youtubei.googleapis.com",
    "youtube.googleapis.com",
    "youtubeembeddedplayer.googleapis.com",
    "twitter.com",
    "x.com",
    "t.co",
    "twimg.com",
    "twttr.com",
    "pscp.tv",
    "periscope.tv",
    "instagram.com",
    "cdninstagram.com"
  ];
  for (var i = 0; i < suffixes.length; i++) {
    var d = suffixes[i];
    if (host === d || dnsDomainIs(host, "." + d)) {
      return "PROXY 127.0.0.1:9";
    }
  }
  return "DIRECT";
}
