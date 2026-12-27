/// The current phase of a match.
///
/// LOBBY -> HEAD_START -> ACTIVE_GAME -> GAME_OVER
enum GamePhase {
  /// Players are joining and the host is configuring rules.
  lobby,
  /// Seekers' map is locked; hiders are scattering during the head start.
  headStart,
  /// Ping loop is active and catching is enabled.
  activeGame,
  /// Match is over; winner summary is shown.
  gameOver,
}

/// Role assigned to a player within a match.
enum PlayerRole {
  hider,
  seeker,
}

/// Outcome of a completed match.
enum MatchWinner {
  seekers,
  hiders,
}