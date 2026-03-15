import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import '../models/contact_model.dart';

class ContactService {
  static final ContactService _instance = ContactService._internal();
  factory ContactService() => _instance;
  ContactService._internal();

  /// Fetch all contacts from device native store
  Future<List<ContactModel>> fetchDeviceContacts() async {
    try {
      final contacts = await FlutterContacts.getContacts(
        withProperties: true,
        withPhoto: false,
      );

      // Offload heavy processing to an Isolate via compute
      return await compute(_processContacts, contacts);
    } catch (e) {
      debugPrint('Error fetching contacts: $e');
      return [];
    }
  }

  /// Add new contact to device native contacts
  Future<bool> addContactToDevice({
    required String name,
    required String phone,
    String? email,
  }) async {
    try {
      final parts = name.trim().split(' ');
      final firstName = parts.first;
      final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';

      final newContact = Contact()
        ..name = Name(first: firstName, last: lastName)
        ..phones = [Phone(phone)];

      if (email != null && email.isNotEmpty) {
        newContact.emails = [Email(email)];
      }

      await FlutterContacts.insertContact(newContact);
      return true;
    } catch (e) {
      debugPrint('Error adding contact: $e');
      return false;
    }
  }
}

/// Top-level function for background isolate processing
List<ContactModel> _processContacts(List<Contact> contacts) {
  final result = <ContactModel>[];
  for (final c in contacts) {
    if (c.phones.isNotEmpty) {
      // String manipulation can be heavy on large lists
      var phone = c.phones.first.number.replaceAll(RegExp(r'\s+'), '');
      phone = _sanitizeString(phone);
      
      if (phone.isNotEmpty) {
        var name = c.displayName.isNotEmpty ? c.displayName : phone;
        name = _sanitizeString(name);
        
        var email = c.emails.isNotEmpty ? c.emails.first.address : null;
        if (email != null) email = _sanitizeString(email);

        result.add(ContactModel(
          id: c.id,
          displayName: name,
          phoneNumber: phone,
          email: email,
          isFromDevice: true,
        ));
      }
    }
  }

  // Sorting is O(n log n) - best done in background
  result.sort((a, b) =>
      a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));

  return result;
}

String _sanitizeString(String input) {
  // Strips characters that are not well-formed UTF-16 (lone surrogates).
  // This regex matches characters in the BMP and correctly formed surrogates,
  // effectively excluding lone surrogates.
  return input.replaceAll(RegExp(r'[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]'), '');
}
