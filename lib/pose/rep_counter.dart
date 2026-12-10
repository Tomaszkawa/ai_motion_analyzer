/// Prosty automat stanów do zliczania powtórzeń na podstawie kąta stawu.
class RepCounter {
  RepCounter({
    this.downThreshold = 90,
    this.upThreshold = 150,
  });

  final double downThreshold;
  final double upThreshold;

  int reps = 0;
  bool _wentDown = false;

  void update(double angleDegrees) {
    if (angleDegrees.isNaN) return;

    if (!_wentDown && angleDegrees <= downThreshold) {
      _wentDown = true;
    } else if (_wentDown && angleDegrees >= upThreshold) {
      reps += 1;
      _wentDown = false;
    }
  }

  void reset() {
    reps = 0;
    _wentDown = false;
  }
}
