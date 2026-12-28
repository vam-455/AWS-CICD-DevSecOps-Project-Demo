from flask import Blueprint, jsonify

main = Blueprint("main", __name__)


@main.route("/", methods=["GET"])
def home():
    return jsonify({
        "application": "AWS DevSecOps Demo",
        "message": "Lesson 10 - Automated CI/CD Pipeline Deployment by Chandu Vamsh Voodem",
        "status": "Running"
    })


@main.route("/health", methods=["GET"])
def health():
    return jsonify({
        "status": "UP",
        "application": "AWS DevSecOps Demo"
    }), 200
