#include <fcntl.h>
#include <stdio.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <unistd.h>

int main(void)
{
    int fd;

    (void)mkdir("/dev", 0755);
    (void)mknod("/dev/console", S_IFCHR | 0600, makedev(5, 1));

    fd = open("/dev/console", O_RDWR);
    if (fd >= 0) {
        (void)dup2(fd, STDIN_FILENO);
        (void)dup2(fd, STDOUT_FILENO);
        (void)dup2(fd, STDERR_FILENO);
        if (fd > STDERR_FILENO)
            (void)close(fd);
    }

    puts("TARGETOK");
    fflush(stdout);

    for (;;)
        pause();
}
