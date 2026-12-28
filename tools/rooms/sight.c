// Which finished rooms can be seen from where (PT29-3), so the game draws only those.
//   gcc -O3 -march=native -o sight sight.c -lm && ./sight boxes.txt out.txt
// boxes.txt: "grid x0 y0 z0 cell nx ny nz step_y", "rays per_cell per_opening", then
// "box x0 y0 z0 x1 y1 z1" (solid), "room bit ..." (a room may have several boxes) and "gap ..." (an opening in a wall).
// From every cell, rays through points on every opening; each room a ray crosses before it
// meets something solid is seen. A room is also seen from any cell it touches, and from the
// neighbours of a cell that sees it. Doors count as open.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
typedef struct { float a[3], b[3]; } B;
static B box[1024], room[64], gap[64]; static int bit[64]; static int nb, nr, ng;
static unsigned s = 7; static float rnd(void) { s ^= s << 13; s ^= s >> 17; s ^= s << 5; return (s >> 8) / 16777216.f; }
static int hit(const B *q, const float *o, const float *inv, float *t0, float *t1) {
  float lo = 0, hi = 1e9;
  for (int i = 0; i < 3; i++) { float u = (q->a[i] - o[i]) * inv[i], v = (q->b[i] - o[i]) * inv[i]; if (u > v) { float w = u; u = v; v = w; } if (u > lo) lo = u; if (v < hi) hi = v; }
  *t0 = lo; *t1 = hi; return lo < hi;
}
int main(int c, char **v) {
  FILE *f = fopen(v[1], "r"); char k[16]; float g[8]; int per = 24, op = 10;
  while (fscanf(f, "%15s", k) == 1) {
    if (!strcmp(k, "grid")) { for (int i = 0; i < 8; i++) fscanf(f, "%f", g + i); }
    else if (!strcmp(k, "rays")) fscanf(f, "%d %d", &per, &op);
    else { B q; if (*k == 'r') fscanf(f, "%d", bit + nr); fscanf(f, "%f %f %f %f %f %f", q.a, q.a + 1, q.a + 2, q.b, q.b + 1, q.b + 2); if (*k == 'b') box[nb++] = q; else if (*k == 'r') room[nr++] = q; else gap[ng++] = q; }
  }
  int nx = g[4], ny = g[5], nz = g[6], n = nx * ny * nz; unsigned *see = calloc(n, 4), *out = calloc(n, 4);
  for (int i = 0; i < n; i++) {
    int x = i % nx, z = (i / nx) % nz, y = i / nx / nz; float lo[3] = {g[0] + x * g[3], g[1] + y * g[7], g[2] + z * g[3]}, sz[3] = {g[3], g[7], g[3]};
    for (int r = 0; r < nr; r++) { int in = 1; for (int a = 0; a < 3; a++) if (lo[a] + sz[a] < room[r].a[a] - 30 || lo[a] > room[r].b[a] + 30) in = 0; if (in) see[i] |= 1u << bit[r]; }
    for (int p = 0; p < per; p++) {
      float o[3]; for (int a = 0; a < 3; a++) o[a] = lo[a] + sz[a] * rnd();
      int solid = 0; for (int q = 0; q < nb; q++) if (o[0] > box[q].a[0] && o[0] < box[q].b[0] && o[1] > box[q].a[1] && o[1] < box[q].b[1] && o[2] > box[q].a[2] && o[2] < box[q].b[2]) solid = 1;
      if (solid) continue;
      for (int w = 0; w < ng; w++) for (int j = 0; j < op; j++) {
        float d[3], inv[3]; for (int a = 0; a < 3; a++) { d[a] = gap[w].a[a] + (gap[w].b[a] - gap[w].a[a]) * rnd() - o[a]; inv[a] = 1.f / (fabsf(d[a]) < 1e-6f ? 1e-6f : d[a]); }
        float end = 1e9, t0, t1; for (int q = 0; q < nb; q++) if (hit(box + q, o, inv, &t0, &t1) && t0 < end) end = t0;
        for (int r = 0; r < nr; r++) if (!(see[i] >> bit[r] & 1) && hit(room + r, o, inv, &t0, &t1) && t0 < end) see[i] |= 1u << bit[r];
      }
    }
  }
  for (int i = 0; i < n; i++) { int x = i % nx, z = (i / nx) % nz, y = i / nx / nz; for (int a = -1; a < 2; a++) for (int b = -1; b < 2; b++) if (x + a >= 0 && x + a < nx && z + b >= 0 && z + b < nz) out[i] |= see[(y * nz + z + b) * nx + x + a]; }
  f = fopen(v[2], "w"); double sum = 0; for (int i = 0; i < n; i++) { fprintf(f, "%u\n", out[i]); sum += __builtin_popcount(out[i]); } fclose(f); printf("%d cells, %.1f rooms each\n", n, sum / n); return 0;
}
