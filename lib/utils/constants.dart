import 'package:flutter/material.dart';

class PropertyOptions {
  PropertyOptions._();

  static const categories = ['Rent', 'Sale', 'Short Stay'];

  static const types = ['House', 'Apartment', 'Room', 'Land', 'Office', 'Construction'];

  static const typeIcons = {
    'House': Icons.house_rounded,
    'Apartment': Icons.apartment_rounded,
    'Room': Icons.bed_rounded,
    'Land': Icons.landscape_rounded,
    'Office': Icons.business_center_rounded,
    'Construction': Icons.construction_rounded,
  };

  static const orderings = {
    'newest': 'Newest first',
    'price_asc': 'Price: low to high',
    'price_desc': 'Price: high to low',
    'popular': 'Most viewed',
    'oldest': 'Oldest first',
  };

  /// Default facilities offered when the server list is unavailable.
  static const facilities = {
    'Parking': Icons.local_parking_rounded,
    'Swimming Pool': Icons.pool_rounded,
    'Garden': Icons.park_rounded,
    'Security': Icons.shield_outlined,
    'Gym': Icons.fitness_center_rounded,
    'Internet': Icons.wifi_rounded,
    'Air Conditioning': Icons.ac_unit_rounded,
    'Furnished': Icons.chair_outlined,
    'Water': Icons.water_drop_outlined,
    'Electricity': Icons.bolt_rounded,
  };

  static IconData facilityIcon(String name) => facilities[name] ?? Icons.check_circle_outline_rounded;

  static const regions = [
    'Arusha', 'Dar es Salaam', 'Dodoma', 'Geita', 'Iringa', 'Kagera', 'Katavi', 'Kigoma', 'Kilimanjaro', 'Lindi',
    'Manyara', 'Mara', 'Mbeya', 'Morogoro', 'Mtwara', 'Mwanza', 'Njombe', 'Pemba', 'Pwani', 'Rukwa', 'Ruvuma',
    'Shinyanga', 'Simiyu', 'Singida', 'Songwe', 'Tabora', 'Tanga', 'Zanzibar',
  ];
}
