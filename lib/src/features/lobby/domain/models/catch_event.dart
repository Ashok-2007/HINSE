import 'package:equatable/equatable.dart';

/// Records a successful catch in a match.
class CatchEvent extends Equatable {
  final String id;
  final String seekerId;
  final String hiderId;
  final String catchCodeUsed;
  final DateTime caughtAt;

  const CatchEvent({
    required this.id,
    required this.seekerId,
    required this.hiderId,
    required this.catchCodeUsed,
    required this.caughtAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'seekerId': seekerId,
      'hiderId': hiderId,
      'catchCodeUsed': catchCodeUsed,
      'caughtAt': caughtAt.millisecondsSinceEpoch,
    };
  }

  factory CatchEvent.fromJson(Map<String, dynamic> json) {
    return CatchEvent(
      id: json['id'] as String,
      seekerId: json['seekerId'] as String,
      hiderId: json['hiderId'] as String,
      catchCodeUsed: json['catchCodeUsed'] as String,
      caughtAt: DateTime.fromMillisecondsSinceEpoch(json['caughtAt'] as int),
    );
  }

  @override
  List<Object?> get props => [
        id,
        seekerId,
        hiderId,
        catchCodeUsed,
        caughtAt,
      ];
}
