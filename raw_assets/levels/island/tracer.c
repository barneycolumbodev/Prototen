// Path tracer for Deep Water (map 4): bakes sunlight, sky and lamps into the
// lightmaps and shoots the camera rays for preview renders. Used from
// tracer.py. Blender isn't needed to build this map.
//   gcc -O3 -march=native -ffast-math -fopenmp -shared -fPIC tracer.c -o _build/tracer.so -lm
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <omp.h>

typedef struct { float x, y, z; } V;
typedef struct { float lo[3]; int32_t left; float hi[3]; int32_t n; } Node; // n>0: leaf, left=first tri

static int NT;
static float *P;            // 9 per tri: v0, e1, e2
static float *UV;           // 6 per tri
static int32_t *LAY;        // atlas slot for alpha (-1: opaque)
static float *ALB, *EMI;    // 3 per tri
static uint8_t *FLAG;       // 1: lets light through (lamp shells), 2: no part in the bake, 4: thin leaf
static const uint8_t *ALPHA; static int ASZ;
static int32_t *IDX;
static Node *N; static int NN;
static float SUN[3], SUNE[3], SUNR;
static float *SKY; static int SW, SH;
static int NL; static float *LI; // 12 per light: pos3, rgb3, radius, range, dir3, cos

static inline V v3(float a, float b, float c) { V v = {a, b, c}; return v; }
static inline V add(V a, V b) { return v3(a.x + b.x, a.y + b.y, a.z + b.z); }
static inline V sub(V a, V b) { return v3(a.x - b.x, a.y - b.y, a.z - b.z); }
static inline V mul(V a, float s) { return v3(a.x * s, a.y * s, a.z * s); }
static inline float dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline V cross(V a, V b) { return v3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x); }
static inline V norm(V a) { return mul(a, 1.0f / sqrtf(dot(a, a) + 1e-20f)); }

typedef struct { uint64_t s; } Rng;
static inline float rf(Rng *r) {
	r->s ^= r->s << 13; r->s ^= r->s >> 7; r->s ^= r->s << 17;
	return (float)((r->s >> 40) * (1.0 / 16777216.0));
}

// ------------------------------------------------------------------ BVH (binned SAH)
static float *CB; // centroid + bounds, 9 per tri
static void grow(float *lo, float *hi, const float *b) {
	for (int k = 0; k < 3; k++) { if (b[k] < lo[k]) lo[k] = b[k]; if (b[k + 3] > hi[k]) hi[k] = b[k + 3]; }
}
static float area(const float *lo, const float *hi) {
	float d[3]; for (int k = 0; k < 3; k++) d[k] = fmaxf(hi[k] - lo[k], 0);
	return d[0] * d[1] + d[1] * d[2] + d[2] * d[0];
}
static void split(int node, int a, int b) {
	Node *nd = &N[node];
	for (int k = 0; k < 3; k++) { nd->lo[k] = 1e30f; nd->hi[k] = -1e30f; }
	float cl[3] = {1e30f, 1e30f, 1e30f}, ch[3] = {-1e30f, -1e30f, -1e30f};
	for (int i = a; i < b; i++) {
		float *c = CB + 9 * IDX[i];
		grow(nd->lo, nd->hi, c + 3);
		for (int k = 0; k < 3; k++) { if (c[k] < cl[k]) cl[k] = c[k]; if (c[k] > ch[k]) ch[k] = c[k]; }
	}
	int n = b - a;
	if (n <= 3) { nd->left = a; nd->n = n; return; }
	enum { B = 16 };
	float best = 1e30f; int bax = -1, bcut = 0;
	for (int ax = 0; ax < 3; ax++) {
		float w = ch[ax] - cl[ax];
		if (w < 1e-6f) continue;
		float lo[B][3], hi[B][3]; int cnt[B];
		for (int q = 0; q < B; q++) { cnt[q] = 0; for (int k = 0; k < 3; k++) { lo[q][k] = 1e30f; hi[q][k] = -1e30f; } }
		for (int i = a; i < b; i++) {
			float *c = CB + 9 * IDX[i];
			int q = (int)((c[ax] - cl[ax]) / w * B); if (q >= B) q = B - 1;
			cnt[q]++; grow(lo[q], hi[q], c + 3);
		}
		float ra[B]; int rc[B]; float l[3] = {1e30f, 1e30f, 1e30f}, h[3] = {-1e30f, -1e30f, -1e30f}; int c = 0;
		for (int q = B - 1; q > 0; q--) {
			if (cnt[q]) { float bb[6] = {lo[q][0], lo[q][1], lo[q][2], hi[q][0], hi[q][1], hi[q][2]}; grow(l, h, bb); }
			c += cnt[q]; ra[q] = c ? area(l, h) : 0; rc[q] = c;
		}
		for (int k = 0; k < 3; k++) { l[k] = 1e30f; h[k] = -1e30f; } c = 0;
		for (int q = 0; q < B - 1; q++) {
			if (cnt[q]) { float bb[6] = {lo[q][0], lo[q][1], lo[q][2], hi[q][0], hi[q][1], hi[q][2]}; grow(l, h, bb); }
			c += cnt[q];
			if (!c || !rc[q + 1]) continue;
			float cost = area(l, h) * c + ra[q + 1] * rc[q + 1];
			if (cost < best) { best = cost; bax = ax; bcut = q; }
		}
	}
	int m;
	if (bax < 0) m = (a + b) / 2;
	else {
		if (n <= 8 && best >= area(nd->lo, nd->hi) * n) { nd->left = a; nd->n = n; return; }
		float w = ch[bax] - cl[bax]; int i = a, j = b - 1;
		while (i <= j) {
			int q = (int)((CB[9 * IDX[i] + bax] - cl[bax]) / w * B); if (q >= B) q = B - 1;
			if (q <= bcut) i++; else { int t = IDX[i]; IDX[i] = IDX[j]; IDX[j] = t; j--; }
		}
		m = i; if (m == a || m == b) m = (a + b) / 2;
	}
	int l = NN; NN += 2; nd->left = l; nd->n = 0;
	split(l, a, m); split(l + 1, m, b);
}

void scene(int nt, const float *verts, const float *uv, const int32_t *lay, const float *alb, const float *emi, const uint8_t *flag,
		const uint8_t *alpha, int asz) {
	free(P); free(UV); free(LAY); free(ALB); free(EMI); free(FLAG); free(IDX); free(N);
	NT = nt; ASZ = asz; ALPHA = alpha;
	P = malloc(nt * 36); UV = malloc(nt * 24); LAY = malloc(nt * 4); ALB = malloc(nt * 12); EMI = malloc(nt * 12); FLAG = malloc(nt); IDX = malloc(nt * 4);
	CB = malloc(nt * 36); N = malloc(sizeof(Node) * (2 * nt + 2));
	memcpy(UV, uv, nt * 24); memcpy(LAY, lay, nt * 4); memcpy(ALB, alb, nt * 12); memcpy(EMI, emi, nt * 12); memcpy(FLAG, flag, nt);
	for (int i = 0; i < nt; i++) {
		const float *v = verts + 9 * i;
		IDX[i] = i;
		for (int k = 0; k < 3; k++) {
			P[9 * i + k] = v[k]; P[9 * i + 3 + k] = v[3 + k] - v[k]; P[9 * i + 6 + k] = v[6 + k] - v[k];
			float lo = fminf(v[k], fminf(v[3 + k], v[6 + k])), hi = fmaxf(v[k], fmaxf(v[3 + k], v[6 + k]));
			CB[9 * i + k] = (lo + hi) * 0.5f; CB[9 * i + 3 + k] = lo - 1e-5f; CB[9 * i + 6 + k] = hi + 1e-5f;
		}
	}
	NN = 1; split(0, 0, nt); free(CB); CB = 0;
}

void lighting(const float *sun, const float *sune, float sunr, const float *sky, int sw, int sh, int nl, const float *li) {
	memcpy(SUN, sun, 12); memcpy(SUNE, sune, 12); SUNR = sunr;
	free(SKY); SW = sw; SH = sh; SKY = malloc(sw * sh * 12); memcpy(SKY, sky, sw * sh * 12);
	free(LI); NL = nl; LI = malloc(nl * 48 + 4); memcpy(LI, li, nl * 48);
}

typedef struct { float t, u, v; int tri; } Hit;

static inline int tri_hit(int i, V o, V d, float tmax, float *t, float *u, float *v) {
	const float *p = P + 9 * i;
	V e1 = v3(p[3], p[4], p[5]), e2 = v3(p[6], p[7], p[8]);
	V q = cross(d, e2); float det = dot(e1, q);
	if (fabsf(det) < 1e-12f) return 0;
	float inv = 1.0f / det; V s = sub(o, v3(p[0], p[1], p[2]));
	float uu = dot(s, q) * inv; if (uu < 0 || uu > 1) return 0;
	V r = cross(s, e1); float vv = dot(d, r) * inv; if (vv < 0 || uu + vv > 1) return 0;
	float tt = dot(e2, r) * inv; if (tt <= 1e-4f || tt >= tmax) return 0;
	*t = tt; *u = uu; *v = vv; return 1;
}
static inline float alpha_at(int i, float u, float v) {
	const float *q = UV + 6 * i; float w = 1 - u - v;
	float s = q[0] * w + q[2] * u + q[4] * v, t = q[1] * w + q[3] * u + q[5] * v;
	s -= floorf(s); t -= floorf(t);
	int x = (int)(s * ASZ), y = (int)(t * ASZ); if (x >= ASZ) x = ASZ - 1; if (y >= ASZ) y = ASZ - 1;
	return ALPHA[(size_t)LAY[i] * ASZ * ASZ + (size_t)y * ASZ + x] * (1.0f / 255);
}
// any: stop at the first hit. mode 0 = bake (skips flag 2, lamp shells don't block), 1 = camera
static int trace(V o, V d, float tmax, int any, int mode, Hit *h) {
	float id[3] = {1.0f / (fabsf(d.x) < 1e-9f ? 1e-9f : d.x), 1.0f / (fabsf(d.y) < 1e-9f ? 1e-9f : d.y), 1.0f / (fabsf(d.z) < 1e-9f ? 1e-9f : d.z)};
	float oo[3] = {o.x, o.y, o.z}; int st[64], sp = 0, cur = 0; h->tri = -1; h->t = tmax;
	for (;;) {
		Node *n = &N[cur];
		if (n->n > 0) {
			for (int k = 0; k < n->n; k++) {
				int i = IDX[n->left + k]; float t, u, v;
				if (mode == 0 && (FLAG[i] & 2)) continue;
				if (mode == 0 && any && (FLAG[i] & 1)) continue;
				if (!tri_hit(i, o, d, h->t, &t, &u, &v)) continue;
				if (LAY[i] >= 0 && alpha_at(i, u, v) < 0.5f) continue;
				h->t = t; h->u = u; h->v = v; h->tri = i;
				if (any) return 1;
			}
		} else {
			int c[2] = {n->left, n->left + 1}; float tn[2];
			for (int q = 0; q < 2; q++) {
				Node *m = &N[c[q]]; float a = 0, b = h->t;
				for (int k = 0; k < 3; k++) {
					float t0 = (m->lo[k] - oo[k]) * id[k], t1 = (m->hi[k] - oo[k]) * id[k];
					a = fmaxf(a, fminf(t0, t1)); b = fminf(b, fmaxf(t0, t1));
				}
				tn[q] = a <= b ? a : 1e30f;
			}
			int f = tn[1] < tn[0];
			if (tn[f] < 1e29f) { if (tn[!f] < 1e29f) st[sp++] = c[!f]; cur = c[f]; continue; }
		}
		if (!sp) break;
		cur = st[--sp];
	}
	return h->tri >= 0;
}

static inline void sky_at(V d, float *c) {
	// Blender axes: u from +Y (north) clockwise, v from the zenith
	float a = atan2f(d.x, d.y) / 6.2831853f; if (a < 0) a += 1;
	float e = acosf(fmaxf(-1, fminf(1, d.z))) / 3.14159265f;
	int x = (int)(a * SW), y = (int)(e * SH); if (x >= SW) x = SW - 1; if (y >= SH) y = SH - 1;
	const float *s = SKY + 3 * (y * SW + x); c[0] = s[0]; c[1] = s[1]; c[2] = s[2];
}
static inline V cosine(V n, Rng *r) {
	float a = 6.2831853f * rf(r), z = 2 * rf(r) - 1, s = sqrtf(fmaxf(0, 1 - z * z));
	V d = v3(n.x + s * cosf(a) * 0.9999f, n.y + s * sinf(a) * 0.9999f, n.z + z * 0.9999f); return norm(d);
}
static inline V sun_dir(Rng *r) {
	float a = 6.2831853f * rf(r), q = SUNR * sqrtf(rf(r)); V s = v3(SUN[0], SUN[1], SUN[2]);
	V t = norm(fabsf(s.z) < 0.9f ? cross(s, v3(0, 0, 1)) : cross(s, v3(1, 0, 0))), b = cross(s, t);
	return norm(add(s, add(mul(t, q * cosf(a)), mul(b, q * sinf(a)))));
}
#define INVPI 0.31830989f
// Sun and lamps at p (outgoing radiance of a white surface: E / pi). one: a single lamp, picked by strength.
static void direct(V p, V n, Rng *r, int nsun, int one, float *c, int thin) {
	Hit h; float s = 0;
	for (int i = 0; i < nsun; i++) {
		V d = sun_dir(r); float k = dot(d, n); if (thin) k = fabsf(k) * 0.75f + 0.12f;
		if (k > 0 && !trace(p, d, 1e4f, 1, 0, &h)) s += k;
	}
	s *= INVPI / nsun; for (int k = 0; k < 3; k++) c[k] = s * SUNE[k];
	float tot = 0, w[128]; int m = NL < 128 ? NL : 128;
	for (int i = 0; i < m; i++) {
		const float *l = LI + 12 * i; V d = sub(v3(l[0], l[1], l[2]), p); float d2 = dot(d, d); w[i] = 0;
		if (d2 > l[7] * l[7]) continue;
		float dist = sqrtf(d2), k = dot(d, n) / (dist + 1e-6f); if (thin) k = fabsf(k);
		if (k <= 0) continue;
		if (l[11] > -1) { float q = -(d.x * l[8] + d.y * l[9] + d.z * l[10]) / (dist + 1e-6f); if (q < l[11]) continue; k *= fminf(1, (q - l[11]) / (1 - l[11]) * 3); }
		float fall = 1 - d2 / (l[7] * l[7]);
		w[i] = k * fall * fall / (d2 + l[6] * l[6] + 0.04f); tot += w[i] * (l[3] + l[4] + l[5]);
	}
	if (tot <= 0) return;
	if (one) {
		float x = rf(r) * tot; int i = 0;
		for (; i < m; i++) { const float *l = LI + 12 * i; x -= w[i] * (l[3] + l[4] + l[5]); if (w[i] > 0 && x <= 0) break; }
		if (i >= m) return;
		const float *l = LI + 12 * i; V d = sub(v3(l[0], l[1], l[2]), p); float dist = sqrtf(dot(d, d));
		if (trace(p, mul(d, 1 / dist), dist - l[6] - 0.02f, 1, 0, &h)) return;
		float pr = w[i] * (l[3] + l[4] + l[5]) / tot; for (int k = 0; k < 3; k++) c[k] += INVPI * w[i] * l[3 + k] / pr;
		return;
	}
	for (int i = 0; i < m; i++) if (w[i] > 0) {
		const float *l = LI + 12 * i; int vis = 0;
		for (int q = 0; q < 2; q++) {
			V j = v3((rf(r) - .5f) * 2 * l[6], (rf(r) - .5f) * 2 * l[6], (rf(r) - .5f) * 2 * l[6]);
			V d = sub(add(v3(l[0], l[1], l[2]), j), p); float dist = sqrtf(dot(d, d));
			vis += !trace(p, mul(d, 1 / dist), dist - l[6] - 0.02f, 1, 0, &h);
		}
		for (int k = 0; k < 3; k++) c[k] += INVPI * w[i] * l[3 + k] * vis * 0.5f;
	}
}
static V tri_n(int i) { const float *p = P + 9 * i; return norm(cross(v3(p[3], p[4], p[5]), v3(p[6], p[7], p[8]))); }

// Light arriving at each point from everywhere. ind: out[3], dir: out[3], back: share of rays that start inside something.
void bake(int n, const float *pos, const float *nrm, const uint8_t *thin, int spp, int nsun, int bounces, float *dir, float *ind, float *back, int seed) {
	#pragma omp parallel for schedule(dynamic, 512)
	for (int i = 0; i < n; i++) {
		Rng r = {((uint64_t)(i + 1) * 0x9E3779B97F4A7C15ULL) ^ ((uint64_t)seed << 32) ^ 0x1234567}; for (int k = 0; k < 4; k++) rf(&r);
		V nn = v3(nrm[3 * i], nrm[3 * i + 1], nrm[3 * i + 2]), p = v3(pos[3 * i], pos[3 * i + 1], pos[3 * i + 2]);
		int th = thin && thin[i];
		p = add(p, mul(nn, 0.006f)); direct(p, nn, &r, nsun, 0, dir + 3 * i, th);
		float a[3] = {0, 0, 0}; int bk = 0;
		for (int s = 0; s < spp; s++) {
			V o = p, m = nn; float w[3] = {1, 1, 1};
			if (th && (s & 1)) m = mul(nn, -1);
			for (int b = 0; b < bounces; b++) {
				V d = cosine(m, &r); Hit h;
				if (!trace(o, d, 1e4f, 0, 0, &h)) { float c[3]; sky_at(d, c); for (int k = 0; k < 3; k++) a[k] += w[k] * c[k]; break; }
				V hn = tri_n(h.tri); int leaf = FLAG[h.tri] & 4;
				if (dot(hn, d) > 0) { if (leaf || LAY[h.tri] >= 0) hn = mul(hn, -1); else { if (b == 0) bk++; break; } }
				const float *al = ALB + 3 * h.tri, *em = EMI + 3 * h.tri;
				o = add(add(o, mul(d, h.t)), mul(hn, 0.004f)); m = hn;
				float c[3]; direct(o, hn, &r, 1, 1, c, leaf);
				float top = 0;
				for (int k = 0; k < 3; k++) { a[k] += w[k] * (fminf(em[k], 6) + al[k] * fminf(c[k], 12)); w[k] *= al[k]; top = fmaxf(top, w[k]); }
				if (top < 0.04f) break;
				if (b > 0) { float q = fminf(0.95f, top * 1.4f); if (rf(&r) > q) break; for (int k = 0; k < 3; k++) w[k] /= q; }
			}
		}
		for (int k = 0; k < 3; k++) ind[3 * i + k] = a[k] / spp;
		back[i] = (float)bk / spp;
	}
}
void camera(int n, const float *o, const float *d, float tmin, float *t, float *uv, int32_t *tri) {
	#pragma omp parallel for schedule(dynamic, 1024)
	for (int i = 0; i < n; i++) {
		Hit h; V dd = v3(d[3 * i], d[3 * i + 1], d[3 * i + 2]);
		trace(add(v3(o[3 * i], o[3 * i + 1], o[3 * i + 2]), mul(dd, tmin)), dd, 1e5f, 0, 1, &h);
		t[i] = h.t + tmin; uv[2 * i] = h.u; uv[2 * i + 1] = h.v; tri[i] = h.tri;
	}
}
void blocked(int n, const float *a, const float *b, uint8_t *out) {
	#pragma omp parallel for schedule(dynamic, 256)
	for (int i = 0; i < n; i++) {
		V p = v3(a[3 * i], a[3 * i + 1], a[3 * i + 2]), q = v3(b[3 * i], b[3 * i + 1], b[3 * i + 2]), d = sub(q, p); float L = sqrtf(dot(d, d)); Hit h;
		out[i] = trace(p, mul(d, 1 / L), L, 1, 1, &h);
	}
}
// Which triangle and point each lightmap texel shows: the nearest within `reach` texels of its centre.
void texels(int nt, const float *uv2, int W, int H, float reach, int32_t *tri, float *bar) {
	float *best = malloc((size_t)W * H * 4); for (size_t i = 0; i < (size_t)W * H; i++) { best[i] = 1e30f; tri[i] = -1; }
	for (int i = 0; i < nt; i++) {
		const float *q = uv2 + 6 * i; float a[2] = {q[0] * W, q[1] * H}, b[2] = {q[2] * W, q[3] * H}, c[2] = {q[4] * W, q[5] * H};
		int x0 = (int)floorf(fminf(a[0], fminf(b[0], c[0])) - reach), x1 = (int)ceilf(fmaxf(a[0], fmaxf(b[0], c[0])) + reach);
		int y0 = (int)floorf(fminf(a[1], fminf(b[1], c[1])) - reach), y1 = (int)ceilf(fmaxf(a[1], fmaxf(b[1], c[1])) + reach);
		if (x0 < 0) x0 = 0; if (y0 < 0) y0 = 0; if (x1 > W) x1 = W; if (y1 > H) y1 = H;
		float e1[2] = {b[0] - a[0], b[1] - a[1]}, e2[2] = {c[0] - a[0], c[1] - a[1]}, det = e1[0] * e2[1] - e1[1] * e2[0];
		if (fabsf(det) < 1e-9f) continue;
		for (int y = y0; y < y1; y++) for (int x = x0; x < x1; x++) {
			float p[2] = {x + 0.5f - a[0], y + 0.5f - a[1]};
			float u = (p[0] * e2[1] - p[1] * e2[0]) / det, v = (e1[0] * p[1] - e1[1] * p[0]) / det, dd = 0;
			if (u < 0 || v < 0 || u + v > 1) {
				float bu = 0, bv = 0; dd = 1e30f; const float *A[3] = {a, b, c}; float U[3] = {0, 1, 0}, W2[3] = {0, 0, 1};
				for (int k = 0; k < 3; k++) {
					const float *s = A[k], *e = A[(k + 1) % 3]; float dx = e[0] - s[0], dy = e[1] - s[1];
					float t = ((x + .5f - s[0]) * dx + (y + .5f - s[1]) * dy) / (dx * dx + dy * dy + 1e-12f); t = t < 0 ? 0 : t > 1 ? 1 : t;
					float qx = s[0] + dx * t - x - .5f, qy = s[1] + dy * t - y - .5f, m = qx * qx + qy * qy;
					if (m < dd) { dd = m; bu = U[k] + (U[(k + 1) % 3] - U[k]) * t; bv = W2[k] + (W2[(k + 1) % 3] - W2[k]) * t; }
				}
				if (dd > reach * reach) continue; u = bu; v = bv;
			}
			size_t k = (size_t)y * W + x; if (dd < best[k]) { best[k] = dd; tri[k] = i; bar[2 * k] = u; bar[2 * k + 1] = v; }
		}
	}
	free(best);
}
