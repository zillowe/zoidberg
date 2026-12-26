#BLOCK
			printf '%s\n' 'int getuid(void) { return 1000; }' 'int geteuid(void) { return 1000; }' > not-root.c
			gcc -shared -fPIC -o not-root.so not-root.c
		
