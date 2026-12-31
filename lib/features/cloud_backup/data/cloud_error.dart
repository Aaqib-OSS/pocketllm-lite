/// Why a cloud backup step failed. The UI turns each kind into plain words.
enum CloudErrorKind {
  invalidUrl,
  invalidKey,
  secretKey,
  unreachable,
  blocked,
  paused,
  setupMissing,
  updateNeeded,
  setupToken,
  wrongPassword,
  emailTaken,
  emailInvalid,
  emailNotConfirmed,
  weakPassword,
  signupsOff,
  sessionExpired,
  storageFull,
  tooLarge,
  rateLimited,
  vaultLocked,
  otherAccount,
  massDelete,
  cancelled,
  server,
}

class CloudError implements Exception {
  const CloudError(this.kind, [this.detail]);

  final CloudErrorKind kind;

  /// Technical text for the error log and job history. Never holds a key,
  /// token or password.
  final String? detail;

  /// Whether trying the same thing again later can work on its own.
  bool get isTemporary => switch (kind) {
        CloudErrorKind.unreachable ||
        CloudErrorKind.blocked ||
        CloudErrorKind.paused ||
        CloudErrorKind.rateLimited ||
        CloudErrorKind.server =>
          true,
        _ => false,
      };

  /// Whether backups stay stopped until the user does something.
  bool get needsUser =>
      kind == CloudErrorKind.paused ||
      (!isTemporary && kind != CloudErrorKind.cancelled);

  @override
  String toString() =>
      detail == null ? 'Cloud backup: ${kind.name}' : '${kind.name}: $detail';
}
