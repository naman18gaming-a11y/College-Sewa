class HostelInfo {
  final String name;
  final String roomNumber;
  final String floor;
  final String wing;
  final String wardenName;
  final String wardenContact;
  final String caretakerName;
  final String caretakerContact;
  final List<String> facilities;

  const HostelInfo({
    required this.name,
    required this.roomNumber,
    required this.floor,
    required this.wing,
    required this.wardenName,
    required this.wardenContact,
    required this.caretakerName,
    required this.caretakerContact,
    required this.facilities,
  });
}

class MessMenuItem {
  final String meal; // Breakfast, Lunch, Snacks, Dinner
  final List<String> items;

  const MessMenuItem({required this.meal, required this.items});
}

class MessDayMenu {
  final String day;
  final MessMenuItem breakfast;
  final MessMenuItem lunch;
  final MessMenuItem snacks;
  final MessMenuItem dinner;

  const MessDayMenu({
    required this.day,
    required this.breakfast,
    required this.lunch,
    required this.snacks,
    required this.dinner,
  });
}
