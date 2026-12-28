from flask import Blueprint, jsonify

main = Blueprint("main", __name__)


@main.route("/", methods=["GET"])
def home():
    return jsonify({
        "application": "AWS DevSecOps Demo",
        "message": "Welcome to our updated AWS DevSecOps CI/CD project - Version 2",
        "status": "Running"
    })


@main.route("/health", methods=["GET"])
def health():
    return jsonify({
        "status": "UP",
        "application": "AWS DevSecOps Demo"
    }), 200
