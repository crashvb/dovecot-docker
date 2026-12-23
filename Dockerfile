FROM crashvb/supervisord:202612232218@sha256:d8f812a2b7e3ff7aa1d7f61448f70da3e92eb20564fc0bcc5169805397f26600
ARG org_opencontainers_image_created=undefined
ARG org_opencontainers_image_revision=undefined
LABEL \
	org.opencontainers.image.authors="Richard Davis <crashvb@gmail.com>" \
	org.opencontainers.image.base.digest="sha256:d8f812a2b7e3ff7aa1d7f61448f70da3e92eb20564fc0bcc5169805397f26600" \
	org.opencontainers.image.base.name="crashvb/supervisord:202612232218" \
	org.opencontainers.image.created="${org_opencontainers_image_created}" \
	org.opencontainers.image.description="Image containing dovecot." \
	org.opencontainers.image.licenses="Apache-2.0" \
	org.opencontainers.image.source="https://github.com/crashvb/dovecot-docker" \
	org.opencontainers.image.revision="${org_opencontainers_image_revision}" \
	org.opencontainers.image.title="crashvb/dovecot" \
	org.opencontainers.image.url="https://github.com/crashvb/dovecot-docker"

# Install packages, download files ...
ARG PYENV_ROOT=/usr/local/share/python
# hadolint ignore=DL3013
RUN docker-apt dovecot-core dovecot-imapd python3 python3-venv && \
	python3 -m venv "${PYENV_ROOT}" && \
	"${PYENV_ROOT}/bin/python" -m pip install --no-cache-dir --upgrade pip setuptools wheel

# Configure: dovecot
ENV DOVECOT_CONFIG=/etc/dovecot DOVECOT_VGID=5000 DOVECOT_VMAIL=/var/mail DOVECOT_VNAME=vmail DOVECOT_VUID=5000
COPY dovecot-* /usr/local/bin/
RUN groupadd --gid=${DOVECOT_VGID} ${DOVECOT_VNAME} && \
	useradd --create-home --gid=${DOVECOT_VGID} --home-dir=/home/${DOVECOT_VNAME} --shell=/usr/sbin/nologin --uid=${DOVECOT_VUID} ${DOVECOT_VNAME} && \
	install --directory --group=root --mode=0775 --owner=root /usr/local/share/dovecot && \
	install --directory --group=vmail --owner=vmail ${DOVECOT_VMAIL} && \
	install --group=dovecot --mode=640 --owner=dovecot /dev/null ${DOVECOT_CONFIG}/users && \
	sed --expression='/!include auth-system.conf.ext/s/^/#/g' \
		--expression='/#!include auth-passwdfile.conf.ext/s/^#//g' \
		--in-place=.dist ${DOVECOT_CONFIG}/conf.d/10-auth.conf && \
	sed --expression="/#log_path = syslog/clog_path = /dev/stderr" \
		--expression="/#info_log_path =/cinfo_log_path = /dev/stdout" \
		--expression="/#log_timestamp =/clog_timestamp = \"%Y-%m-%d %H:%M:%S \"" \
		--in-place=.dist ${DOVECOT_CONFIG}/conf.d/10-logging.conf && \
	sed --expression="/#mail_gid =/cmail_gid=${DOVECOT_VGID}" \
		--expression="/#mail_uid =/cmail_uid=${DOVECOT_VUID}" \
		--in-place=.dist ${DOVECOT_CONFIG}/conf.d/10-mail.conf && \
	sed --expression="/#port = 143/cport = 0" \
		--expression="/#port = 110/cport = 0" \
		--in-place=.dist ${DOVECOT_CONFIG}/conf.d/10-master.conf && \
	sed --expression="s!${DOVECOT_CONFIG}/private/dovecot.pem!/etc/ssl/certs/dovecot.crt!g" \
		--expression="s!${DOVECOT_CONFIG}/private/dovecot.key!/etc/ssl/private/dovecot.key!g" \
		--expression="/#ssl_ca =/cssl_ca = /etc/ssl/certs/dovecotca.crt" \
		--in-place=.dist ${DOVECOT_CONFIG}/conf.d/10-ssl.conf && \
	sed --expression="/#lda_mailbox_autocreate =/clda_mailbox_autocreate = yes" \
		--expression="/#lda_mailbox_autosubscribe =/clda_mailbox_autosubscribe = yes" \
		--in-place=.dist ${DOVECOT_CONFIG}/conf.d/15-lda.conf && \
	mv ${DOVECOT_CONFIG} /usr/local/share/dovecot/config

# Configure: python
RUN echo "export PYENV_ROOT=\"${PYENV_ROOT}\"" > /etc/profile.d/pyenv.sh && \
	echo "export PATH=\"\${PATH}:\${PYENV_ROOT}/bin\"" >> /etc/profile.d/pyenv.sh && \
	chmod 0755 /etc/profile.d/pyenv.sh

# Configure: supervisor
COPY supervisord.dovecot.conf /etc/supervisor/conf.d/dovecot.conf

# Configure: entrypoint
COPY entrypoint.dovecot /etc/entrypoint.d/dovecot

# Configure: healthcheck
COPY healthcheck.dovecot /etc/healthcheck.d/dovecot

EXPOSE 993/tcp

VOLUME ${DOVECOT_CONFIG} ${DOVECOT_VMAIL}
