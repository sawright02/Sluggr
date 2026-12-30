import 'package:flutter_test/flutter_test.dart';
import 'package:sluggr/data/photo_query.dart';

void main() {
  test('reads the player from a front', () {
    expect(photoQueries('TOPPS\nANGELS\nMIKE TROUT\nOUTFIELD'), [
      'mike trout topps',
    ]);
    expect(photoQueries('SEATTLE MARINERS\nKEN GRIFFEY JR.\nOF'), [
      'ken griffey',
    ]);
    // Names split over two lines, or beside the team.
    expect(photoQueries('RONALD\nACUÑA JR.\nBRAVES'), ['ronald acuna']);
    expect(photoQueries("Paul O'Neill • Yankees"), ['paul o neill']);
    expect(photoQueries('J.D. MARTINEZ'), ['j d martinez']);
  });

  test('adds the year, brand and number from a back', () {
    expect(
      photoQueries(
        'US175\nMIKE TROUT\nHEIGHT 6\'1" WEIGHT 217 BATS RIGHT\n'
        'COMPLETE MAJOR LEAGUE BATTING RECORD\n2009 AZL ANGELS .360\n'
        '2010 CEDAR RAPIDS .362\nTrout was the youngest player in the game.\n'
        '© 2011 THE TOPPS COMPANY, INC.',
      ),
      ['mike trout 2011 topps us175', 'mike trout topps'],
    );
  });

  test('reads a slab label', () {
    expect(
      photoQueries('2011 TOPPS UPDATE\nMIKE TROUT\nPSA 10\nGEM MT\n12345678'),
      ['mike trout 2011 topps update', 'mike trout topps update'],
    );
  });

  test('reads football cards', () {
    expect(
      photoQueries('DONRUSS\nRATED ROOKIE\nJAXSON DART\nNEW YORK GIANTS\nQB'),
      ['jaxson dart donruss'],
    );
    expect(
      photoQueries('KANSAS CITY CHIEFS\nPATRICK MAHOMES II\nQUARTERBACK'),
      ['patrick mahomes'],
    );
    expect(
      photoQueries(
        'PATRICK MAHOMES II\nNFL PASSING RECORD\nYDS TD INT\n'
        '© 2023 PANINI AMERICA\nDONRUSS FOOTBALL',
      ).first,
      startsWith('patrick mahomes 2023 donruss'),
    );
  });

  test('skips a year it can’t be sure of', () {
    expect(photoQueries('DEREK JETER\n1992 GCL\n1993 GREENSBORO'), [
      'derek jeter',
    ]);
  });

  test('puts the name mentioned most first', () {
    expect(
      photoQueries('CEDAR RAPIDS\nMIKE TROUT\nTrout hit .326 there.').first,
      'mike trout',
    );
  });

  test('searches by a distinctive number when there is no name', () {
    expect(photoQueries('US250\n© 2018 TOPPS'), ['2018 topps us250']);
    expect(photoQueries('US250'), isEmpty);
    expect(photoQueries('279\nAVG .314\nHR 10'), isEmpty);
    expect(photoQueries(''), isEmpty);
  });
}
