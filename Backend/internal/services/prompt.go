package services

func BuildRecommendationPrompt(favorites []string, excluded map[string]bool) string {
	prompt := "Genera recomendaciones basadas en estas películas favoritas del usuario:\n"
	for _, t := range favorites {
		prompt += "- " + t + "\n"
	}
	prompt += "\nPelículas ya recomendadas/excluidas (no deben aparecer en los resultados):\n"
	for t := range excluded {
		prompt += "- " + t + "\n"
	}
	prompt += "\nInstrucción importante: No recomiendes ninguna película que aparezca en la lista de excluidas anterior. "
	prompt += "Recomienda 3 películas populares/bien conocidas que existan seguro en TMDB. "
	prompt += "Devuelve UNICAMENTE un JSON con el formato: {\"movies\": [\"Title1\", \"Title2\", \"Title3\"]}. "
	prompt += "No incluyas texto adicional, explicaciones o razones, solo el JSON."
	return prompt
}

func BuildGeneralRecommendationPrompt(excluded map[string]bool) string {
	prompt := "Recomienda 3 películas populares, clásicas o aclamadas por la crítica que existan seguro en TMDB. Devuelve únicamente un JSON con el formato: {\"movies\": [\"Titulo1\", \"Titulo2\", \"Titulo3\"]}. No incluyas explicaciones ni texto adicional."
	if len(excluded) > 0 {
		prompt += "\nNo recomiendes ninguna de estas películas, que ya fueron recomendadas:\n"
		for t := range excluded {
			prompt += "- " + t + "\n"
		}
	}
	return prompt
}
