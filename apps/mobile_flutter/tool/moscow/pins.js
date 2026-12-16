export function badge(c, animal) {
  c.save();
  function dot(x, y, r, col) {
    c.beginPath();
    c.arc(x, y, r, 0, Math.PI * 2);
    c.fillStyle = col;
    c.fill();
  }
  function paint(path, color, stroke, width) {
    const p = new Path2D(path);
    c.lineCap = 'round';
    c.lineJoin = 'round';
    if (stroke) {
      c.lineWidth = width;
      c.strokeStyle = stroke;
      c.stroke(p);
    }
    if (color) {
      c.fillStyle = color;
      c.fill(p);
    }
  }
  const milk = '#fff1d7',
    night = '#212347',
    gold = '#fff599';
  dot(50, 50, 48.5, milk);
  dot(50, 50, 45.4, night);
  c.setLineDash([1.68, 3.8]);
  c.lineWidth = 1;
  c.strokeStyle = '#ffcb75';
  c.beginPath();
  c.arc(50, 50, 42, 0, Math.PI * 2);
  c.stroke();
  c.setLineDash([]);
  if (animal === 'fox') {
    paint(
      'M20 23 L40 35 Q50 32 60 35 L80 23 L76 47 L83 58 L63 69 Q50 85 37 69 L17 58 L24 47 Z',
      '#fd7534',
      milk,
      3,
    );
    paint('M25 30L29 46L36 38Z M75 30L71 46L64 38Z', '#772138');
    paint('M23 57Q37 49 50 66Q63 49 77 57L62 68Q50 82 38 68Z', milk);
    paint('M40 38L50 58L60 38Q50 35 40 38', '#ffbb49');
    paint('M44 63 Q50 60 56 63 Q55 68 50 69 Q45 68 44 63', night);
    for (const x of [38, 62]) {
      dot(x, 51, 3.8, night);
      dot(x - 1, 50, 1.2, milk);
    }
  } else {
    paint(
      'M66 57 Q66 39 46 38 Q18 35 17 56 Q14 76 45 76 Q73 77 77 52 Q89 48 84 36 Q76 36 73 43 Q68 35 60 36 Q60 47 69 51 Z',
      '#31baf5',
      milk,
      3,
    );
    paint('M18 58 Q30 69 57 67 Q68 65 75 56 Q67 76 42 75 Q19 74 18 58', milk);
    paint('M43 58Q52 67 58 58Q54 66 50 66Q45 65 43 58', '#15679e');
    dot(31, 52, 3.6, night);
    dot(30, 51, 1.2, milk);
    dot(26, 58, 2.4, '#ff9c85');
    paint('M40 32 Q37 21 28 25 M42 31 Q44 20 52 21 M41 29L40 17', null, '#97edff', 3);
  }
  for (const [x, y, r] of animal === 'fox'
    ? [
        [50, 22, 6],
        [24, 68, 2],
        [71, 74, 3],
      ]
    : [
        [67, 25, 5],
        [22, 36, 3],
        [73, 69, 3],
      ]) {
    c.save();
    c.translate(x, y);
    c.scale(r, r);
    paint('M0 -1L.24 -.25 L1 0 L.24 .25 L0 1 L-.25 .25L-1 0L-.25 -.25Z', gold);
    c.restore();
  }
  c.restore();
}
