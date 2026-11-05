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
  const AdListIndex(
    this.items, {
    this.every,
    this.adPositions = const [1, 3],
    this.repeatEvery = 4,
  });
  final int items;
  final int? every;
  final List<int> adPositions;
  final int repeatEvery;

  bool isAd(int index) {
    if (items <= 0) return false;
    if (every != null) {
      return every! > 0 && (index + 1) % (every! + 1) == 0;
    }
    if (items == 1 && index > 1) return false;
    if (adPositions.contains(index)) return true;
    if (repeatEvery > 0 && adPositions.isNotEmpty && index > adPositions.last) {
      final offset = index - adPositions.last;
      return offset % (repeatEvery + 1) == 0;
    }
    return false;
  }

  int get count {
    if (items <= 0) return 0;
    if (every != null) {
      return items + (every! > 0 ? items ~/ every! : 0);
    }
    var dataCount = 0;
    var index = 0;
    while (dataCount < items) {
      if (!isAd(index)) {
        dataCount++;
      }
      index++;
    }
    if (isAd(index)) {
      index++;
    }
    return index;
  }

  int dataIndex(int index) {
    if (every != null) {
      return every! > 0 ? index - (index + 1) ~/ (every! + 1) : index;
    }
    var adCount = 0;
    for (var i = 0; i < index; i++) {
      if (isAd(i)) adCount++;
    }
    return (index - adCount).clamp(0, items > 0 ? items - 1 : 0);
  }
}
