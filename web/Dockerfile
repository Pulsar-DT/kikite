FROM nginx:alpine
COPY build/web /usr/share/nginx/html
COPY web/nginx.conf /etc/nginx/conf.d/default.conf
COPY web/settings.example.js /usr/share/nginx/html/settings.example.js
# Default settings file; mount a real web/settings.js over it to configure the deployment.
RUN echo 'window.__KIKITE_SETTINGS__ = {};' > /usr/share/nginx/html/settings.js
RUN rm -f /usr/share/nginx/html/Dockerfile /usr/share/nginx/html/nginx.conf
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]