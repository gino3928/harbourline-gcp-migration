FROM mirror.gcr.io/library/python:3.12-slim
RUN pip install --no-cache-dir flask pymysql cryptography
COPY app.py /app/app.py
CMD ["python", "/app/app.py"]
