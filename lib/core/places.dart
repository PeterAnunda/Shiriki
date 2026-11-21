/// Towns offered when someone can't or won't share their device location.
class Place {
  const Place(this.name, this.lat, this.lng);
  final String name;
  final double lat;
  final double lng;
}

const kenyanTowns = <Place>[
  Place('Nairobi CBD', -1.2864, 36.8172),
  Place('Westlands', -1.2676, 36.8108),
  Place('Kasarani', -1.2219, 36.8996),
  Place('Embakasi', -1.3195, 36.8936),
  Place('Rongai', -1.3964, 36.7550),
  Place('Kitengela', -1.4762, 36.9600),
  Place('Kikuyu', -1.2463, 36.6629),
  Place('Kiambu', -1.1714, 36.8356),
  Place('Ruiru', -1.1466, 36.9611),
  Place('Juja', -1.1027, 37.0144),
  Place('Thika', -1.0388, 37.0834),
  Place('Machakos', -1.5177, 37.2634),
  Place('Nyeri', -0.4201, 36.9476),
  Place('Nakuru', -0.3031, 36.0800),
  Place('Eldoret', 0.5143, 35.2698),
  Place('Kisumu', -0.0917, 34.7680),
  Place('Mombasa', -4.0435, 39.6682),
];
