ivec2 wrapped(ivec2 p, ivec2 size) {
	return (p + size * (1 + abs(p) / size)) % size;
}
