/// Ad eligibility is independent of the SDK, document data and navigation.
class AdPolicy {
  int forwardTransitions = 0, fullScreens = 0;
  DateTime? lastFullScreen, lastCollapsible;
  bool transition(
    int from,
    int to, {
    required DateTime now,
    bool keyboard = false,
    bool busy = false,
    bool foreground = true,
  }) {
    if (busy ||
        keyboard ||
        !foreground ||
        to <= from ||
        from < 1 ||
        !(to == 3 || to == 4)) {
      return false;
    }
    forwardTransitions++;
    return fullScreens < 4 &&
        forwardTransitions >= 3 &&
        (lastFullScreen == null ||
            now.difference(lastFullScreen!) >= const Duration(minutes: 3));
  }

  void shown(DateTime now) {
    fullScreens++;
    forwardTransitions = 0;
    lastFullScreen = now;
  }

  bool takeCollapsible(DateTime now) {
    if (lastCollapsible != null &&
        now.difference(lastCollapsible!) < const Duration(minutes: 15)) {
      return false;
    }
    lastCollapsible = now;
    return true;
  }
}

class AdListIndex {
  const AdListIndex(this.items, {this.every = 6});
  final int items, every;
  int get count => items + (every > 0 ? items ~/ every : 0);
  bool isAd(int index) => every > 0 && (index + 1) % (every + 1) == 0;
  int dataIndex(int index) =>
      every > 0 ? index - (index + 1) ~/ (every + 1) : index;
}
