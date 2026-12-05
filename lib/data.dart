import 'package:flutter/widgets.dart';

/// One post in the feed. The three subjects show the same list, built from
/// their own library's widgets.
class Post {
  const Post({
    required this.author,
    required this.avatar,
    required this.time,
    required this.text,
    required this.photo,
    required this.tags,
    required this.likes,
    required this.comments,
  });

  final String author;
  final ImageProvider avatar;
  final String time;
  final String text;
  final ImageProvider photo;
  final List<String> tags;
  final int likes;
  final int comments;
}

const _photoFiles = [
  'post_breakfast',
  'post_brunch',
  'post_festival',
  'post_hike',
  'post_lisbon_1',
  'post_lisbon_2',
  'post_lisbon_3',
  'post_puppy',
];

const _people = [
  ('Hana Sato', 'avatar_hana'),
  ('Inès Moreau', 'avatar_ines'),
  ('Jonas Berg', 'avatar_jonas'),
  ('Maya Cohen', 'avatar_maya'),
  ('Mei Lin', 'avatar_mei'),
  ('Noah Fischer', 'avatar_noah'),
  ('Oliver Grant', 'avatar_oliver'),
  ('Zara Okafor', 'avatar_zara'),
];

const _texts = [
  'Slow Sunday morning. Fresh bread from the corner bakery and absolutely '
      'no plans until the afternoon.',
  'Tried the new place on the square. The pancakes were worth the queue, '
      'the coffee was worth a second visit.',
  'Three days of music, mud and the best people. Already counting down to '
      'next year.',
  'Made it to the ridge just before the clouds rolled in. Legs are done, '
      'heart is full.',
  'Lisbon, you have my heart. Every street is a staircase and every '
      'staircase has a view.',
  'Tram 28 at golden hour. Packed, rattling, and somehow the best ride in '
      'the city.',
  'Last evening by the river. Already planning how to come back.',
  'Meet Biscuit. He has eaten one shoe, two socks and all of our hearts.',
];

const _times = ['2 min', '18 min', '1 h', '3 h', '5 h', 'Yesterday'];

const _tagSets = [
  ['weekend', 'food'],
  ['brunch', 'city'],
  ['music', 'friends'],
  ['outdoors', 'hiking'],
  ['travel', 'lisbon'],
  ['travel', 'photo'],
  ['sunset', 'river'],
  ['dogs', 'home'],
];

/// The width photos are decoded at: the same bytes in every subject, so the
/// libraries are compared, not the image cache.
const photoCacheWidth = 900;
const avatarCacheWidth = 120;

ImageProvider _photo(String name) =>
    ResizeImage(AssetImage('assets/images/$name.jpg'), width: photoCacheWidth);

ImageProvider _avatar(String name) => ResizeImage(
  AssetImage('assets/images/$name.jpg'),
  width: avatarCacheWidth,
);

/// Long enough that the scripted scroll never reaches the end.
const postCount = 300;

final List<Post> posts = List.generate(postCount, (i) {
  final person = _people[(i * 3) % _people.length];
  return Post(
    author: person.$1,
    avatar: _avatar(person.$2),
    time: _times[i % _times.length],
    text: _texts[i % _texts.length],
    photo: _photo(_photoFiles[i % _photoFiles.length]),
    tags: _tagSets[i % _tagSets.length],
    likes: 12 + (i * 37) % 480,
    comments: (i * 13) % 64,
  );
});

/// Every image the feed shows, for precaching before a run.
final List<ImageProvider> allImages = [
  for (final name in _photoFiles) _photo(name),
  for (final person in _people) _avatar(person.$2),
];

const sheetRows = [
  ('Share to story', 'Your followers see it for 24 hours'),
  ('Send in a message', 'Pick friends or a group'),
  ('Copy link', 'Anyone with the link can see it'),
  ('Save post', 'Find it later under Saved'),
  ('Turn on notifications', 'Hear about new comments'),
];

const menuRows = [
  'Mark all as read',
  'Sort by newest',
  'Hide reposts',
  'Settings',
];
