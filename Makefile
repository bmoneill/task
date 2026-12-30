.POSIX:

include config.mk

install:
	mkdir -p $(DESTDIR)/$(PREFIX)/bin
	cp -f task.sh $(DESTDIR)$(PREFIX)/bin/task
	chmod 755 $(DESTDIR)$(PREFIX)/bin/task
	mkdir -p $(DESTDIR)/$(MANPREFIX)/man1
	cp -f task.1 $(DESTDIR)/$(MANPREFIX)/man1
	chmod 644 $(DESTDIR)$(MANPREFIX)/man1/task.1

uninstall:
	rm -f $(DESTDIR)/$(PREFIX)/bin/task
	rm -f $(DESTDIR)/$(PREFIX)/share/man/man1/task.1

.PHONY: install uninstall
