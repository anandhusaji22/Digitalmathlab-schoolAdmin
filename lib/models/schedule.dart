class Schedule {
  final String dayOfWeek;
  final String startTime;
  final String endTime;
  final String? room;

  Schedule({
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    this.room,
  });

  Map<String, dynamic> toMap() {
    return {
      'dayOfWeek': dayOfWeek,
      'startTime': startTime,
      'endTime': endTime,
      'room': room,
    };
  }

  factory Schedule.fromMap(Map<String, dynamic> map) {
    return Schedule(
      dayOfWeek: map['dayOfWeek'] ?? '',
      startTime: map['startTime'] ?? '',
      endTime: map['endTime'] ?? '',
      room: map['room'],
    );
  }
}

