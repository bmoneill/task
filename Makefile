.POSIX:

# defaults, overridden by config.mk if it exists
include config.def.mk
-include config.mk

all:

install:
	mkdir -p $(DESTDIR)$(PREFIX)/bin
	rm -f $(DESTDIR)$(PREFIX)/bin/task
	cp -f task.sh $(DESTDIR)$(PREFIX)/bin/task
	chmod 755 $(DESTDIR)$(PREFIX)/bin/task
	mkdir -p $(DESTDIR)$(MANPREFIX)/man1
	cp -f task.1 $(DESTDIR)$(MANPREFIX)/man1
	chmod 644 $(DESTDIR)$(MANPREFIX)/man1/task.1

uninstall:
	rm -f $(DESTDIR)$(PREFIX)/bin/task
	rm -f $(DESTDIR)$(MANPREFIX)/man1/task.1

.PHONY: all install uninstall
