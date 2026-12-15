# Imagem do protótipo: interface web (Flask), servidor MCP e serviço de monitorização (LogLLM na GPU).
# A interface web arranca o servidor MCP e o serviço de monitorização como subprocessos, tal como
# fora do contentor. Os pesos dos modelos (Meta-Llama-3-8B, bert-base-uncased), os adaptadores LoRA
# e os logs não entram na imagem: são montados como volumes pelo docker-compose.yml.
FROM python:3.11-slim

ENV PYTHONUNBUFFERED=1 \
    PYTHONUTF8=1 \
    PIP_NO_CACHE_DIR=1 \
    KMP_DUPLICATE_LIB_OK=TRUE
WORKDIR /app

# PyTorch com CUDA 13.0 e transformers: as mesmas versões do ambiente de desenvolvimento (focus-gpu),
# que o requirements.txt não fixa.
RUN pip install torch==2.12.0 --index-url https://download.pytorch.org/whl/cu130 \
 && pip install transformers==5.10.2
COPY requirements.txt constraints-docker.txt ./
RUN pip install -r requirements.txt -c constraints-docker.txt

COPY . .

# Dentro da rede do Docker, os serviços de dados e o motor de inferência estão noutros contentores:
# o .env passa a apontar para os nomes dos serviços em vez de localhost. O servidor MCP corre no
# mesmo contentor e continua em localhost:9400.
RUN [ -f app/.env ] || cp app/.env.example app/.env; sed -i \
      -e 's#@localhost:5433/#@postgres:5432/#g' \
      -e 's#http://localhost:9200#http://elasticsearch:9200#g' \
      -e 's#^CHROMA_HOST=localhost#CHROMA_HOST=chromadb#' \
      -e 's#http://localhost:11434#http://ollama:11434#g' \
      app/.env

EXPOSE 5000
CMD ["python", "-m", "flask", "--app", "app", "run", "--host", "0.0.0.0", "--port", "5000"]
