// Starts a game with the app's control block (fg_control_shm.h) for its pid and changes the
// menu's frame cap on a schedule, as the in-game menu does. The clock starts once a file shows
// up in <dir>, where the frame counter writes at the first frame.
//
//   capgame <dir> <fps>@<seconds> [<fps>@<seconds>...] -- <command...>
//
// Exits with the command's status; the block is removed after it.

#include <dirent.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#include "../../framegen/fg_control_shm.h"

static double now(void)
{
	struct timespec t;
	clock_gettime(CLOCK_MONOTONIC, &t);
	return (double)t.tv_sec + (double)t.tv_nsec / 1e9;
}

static int has_file(const char *dir)
{
	DIR *d = opendir(dir);
	if (d == NULL)
		return 0;
	struct dirent *e;
	int found = 0;
	while (!found && (e = readdir(d)) != NULL)
		found = e->d_name[0] != '.';
	closedir(d);
	return found;
}

static void set_cap(FGControlBlock *b, float fps)
{
	uint32_t seq = b->sequence;
	__atomic_store_n(&b->sequence, seq | 1, __ATOMIC_RELEASE);
	__atomic_thread_fence(__ATOMIC_SEQ_CST);
	b->frame_cap_fps = fps;
	__atomic_store_n(&b->sequence, (seq | 1) + 1, __ATOMIC_RELEASE);
}

int main(int argc, char **argv)
{
	int dash = 0;
	for (int i = 1; i < argc; i++)
		if (strcmp(argv[i], "--") == 0) {
			dash = i;
			break;
		}
	if (argc < 5 || dash < 3 || dash == argc - 1) {
		fprintf(stderr, "usage: capgame <dir> <fps>@<seconds>... -- <command...>\n");
		return 2;
	}
	int steps = dash - 2;
	float *fps = calloc((size_t)steps, sizeof(float));
	double *at = calloc((size_t)steps, sizeof(double));
	for (int i = 0; i < steps; i++)
		if (sscanf(argv[i + 2], "%f@%lf", &fps[i], &at[i]) != 2) {
			fprintf(stderr, "capgame: bad step %s\n", argv[i + 2]);
			return 2;
		}

	int gate[2];
	if (pipe(gate) != 0)
		return 3;
	pid_t child = fork();
	if (child < 0)
		return 3;
	if (child == 0) {
		char go;
		close(gate[1]);
		if (read(gate[0], &go, 1) != 1)
			_exit(127);
		close(gate[0]);
		execvp(argv[dash + 1], argv + dash + 1);
		_exit(127);
	}
	close(gate[0]);

	char name[48];
	snprintf(name, sizeof(name), FG_CONTROL_NAME, child);
	int fd = shm_open(name, O_RDWR | O_CREAT | O_TRUNC, 0600);
	FGControlBlock *b = NULL;
	if (fd >= 0 && ftruncate(fd, FG_CONTROL_SIZE) == 0) {
		void *map = mmap(NULL, FG_CONTROL_SIZE, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
		b = map == MAP_FAILED ? NULL : map;
	}
	if (fd >= 0)
		close(fd);
	if (b == NULL) {
		kill(child, SIGKILL);
		waitpid(child, NULL, 0);
		shm_unlink(name);
		return 3;
	}
	b->version = FG_CONTROL_VERSION;
	b->size = FG_CONTROL_SIZE;
	b->pid = child;
	b->hud_scale = 100;
	b->battery_percent = -1;
	b->gpu_watts = -1;
	b->frame_cap_fps = steps > 0 && at[0] <= 0 ? fps[0] : 0;
	__atomic_store_n(&b->magic, FG_CONTROL_MAGIC, __ATOMIC_RELEASE);
	(void)!write(gate[1], "g", 1);
	close(gate[1]);

	int status = 0;
	double start = 0;
	int next = 0;
	for (;;) {
		pid_t w = waitpid(child, &status, WNOHANG);
		if (w == child)
			break;
		double t = now();
		if (start == 0 && has_file(argv[1]))
			start = t;
		while (start > 0 && next < steps && t - start >= at[next]) {
			set_cap(b, fps[next]);
			next++;
		}
		struct timespec tick = { 0, 2000000 };
		nanosleep(&tick, NULL);
	}
	shm_unlink(name);
	return WIFEXITED(status) ? WEXITSTATUS(status) : 1;
}
