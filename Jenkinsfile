pipeline {
    agent any

    environment {
        // Name of the SSH private key credential configured in Jenkins Credentials Manager
        SSH_CREDENTIAL_ID = 'elitemart-ssh-key'
        
        // Target Application Server Public IP (Get this from Terraform outputs)
        APP_SERVER_IP = 'YOUR_APP_SERVER_PUBLIC_IP'
        
        // Target SSH User
        SSH_USER = 'ubuntu'
        
        // Deployment Path on App Server
        DEPLOY_PATH = '/opt/elitemart'
        
        // RDS Database Host/Endpoint (Get this from Terraform outputs)
        DB_HOST = 'YOUR_RDS_DATABASE_ADDRESS'
        DB_NAME = 'elitemart_db'
        DB_USER = 'elitemart'
        DB_PASS = 'elitemart123'
    }

    stages {
        stage('Checkout') {
            steps {
                // Checkout codebase from SCM (GitHub)
                checkout scm
            }
        }

        stage('Build') {
            steps {
                echo 'Building Application with Maven...'
                sh 'mvn clean package -DskipTests'
            }
        }

        stage('Deploy') {
            steps {
                echo 'Deploying JAR and restarting service on EC2...'
                sshagent([env.SSH_CREDENTIAL_ID]) {
                    // 1. Copy the JAR to the App Server
                    sh "scp -o StrictHostKeyChecking=no target/elitemart-1.0.0.jar ${env.SSH_USER}@${env.APP_SERVER_IP}:${env.DEPLOY_PATH}/elitemart.jar"
                    
                    // 2. Generate/update the environment file with the database endpoint
                    sh """
                        ssh -o StrictHostKeyChecking=no ${env.SSH_USER}@${env.APP_SERVER_IP} "
                            echo 'SPRING_DATASOURCE_URL=jdbc:mysql://${env.DB_HOST}:3306/${env.DB_NAME}?useSSL=false&serverTimezone=UTC&allowPublicKeyRetrieval=true&createDatabaseIfNotExist=true' > ${env.DEPLOY_PATH}/elitemart.env
                            echo 'SPRING_DATASOURCE_USERNAME=${env.DB_USER}' >> ${env.DEPLOY_PATH}/elitemart.env
                            echo 'SPRING_DATASOURCE_PASSWORD=${env.DB_PASS}' >> ${env.DEPLOY_PATH}/elitemart.env
                            chmod 600 ${env.DEPLOY_PATH}/elitemart.env
                        "
                    """
                    
                    // 3. Restart the systemd service to apply changes
                    sh "ssh -o StrictHostKeyChecking=no ${env.SSH_USER}@${env.APP_SERVER_IP} 'sudo systemctl restart elitemart.service'"
                }
            }
        }
    }
}
