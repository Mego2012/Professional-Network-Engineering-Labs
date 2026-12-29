# Lab 01-07: deliberately weak image definition (the hadolint/trivy findings are the exercise).
FROM python:3.9
ADD . /app
WORKDIR /app
RUN pip install -r requirements.txt
RUN mkdir -p /data && python -c "import sqlite3;c=sqlite3.connect('/data/invoices.db');c.execute('create table invoices(id integer primary key, owner text, amount real)');c.executemany('insert into invoices(owner,amount) values(?,?)',[('alice',120.5),('bob',990.0),('carol',42.0)]);c.commit()"
EXPOSE 8080
CMD python app.py
